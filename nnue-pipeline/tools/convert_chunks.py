#!/usr/bin/env python3
"""Convert dumped NNUE tensors into a chunked binary payload + manifest.

Format LNNUE-CHUNKS-1:
  payload = concatenation of tensor logical bytes in metadata order
  chunks  = payload split into <=chunk-size files (chunk_0000.bin, ...)
  manifest.json records per-tensor offset/length/dtype/shape/sha256 and
  per-chunk size/sha256, plus the whole-payload sha256. Lossless by construction;
  --verify reassembles and re-hashes everything.
"""
import argparse
import hashlib
import json
from pathlib import Path


def convert(dump_dir: Path, out_dir: Path, chunk_size: int):
    meta = json.loads((dump_dir / "metadata.json").read_text())
    out_dir.mkdir(parents=True, exist_ok=True)
    chunks = []
    tensors = []
    total_h = hashlib.sha256()
    offset = 0
    buf = bytearray()
    chunk_idx = 0

    def flush():
        nonlocal chunk_idx, buf
        if not buf:
            return
        data = bytes(buf)
        name = f"chunk_{chunk_idx:04d}.bin"
        (out_dir / name).write_bytes(data)
        chunks.append({"file": name, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()})
        chunk_idx += 1
        buf = bytearray()

    for t in meta["tensors"]:
        src = dump_dir / "tensors" / (t["name"].replace(".", "_") + ".bin")
        size = src.stat().st_size
        if size != t["logical_bytes"]:
            raise ValueError(f"{t['name']}: size {size} != metadata {t['logical_bytes']}")
        tensors.append({
            "name": t["name"], "dtype": t["dtype"], "shape": t["shape"],
            "elements": t["elements"], "offset": offset, "length": size,
            "sha256": t["sha256"],
        })
        with src.open("rb") as f:
            while True:
                piece = f.read(1024 * 1024)
                if not piece:
                    break
                total_h.update(piece)
                view = memoryview(piece)
                while view:
                    take = min(chunk_size - len(buf), len(view))
                    buf += view[:take]
                    view = view[take:]
                    if len(buf) == chunk_size:
                        flush()
        offset += size
    flush()
    return {
        "format": "LNNUE-CHUNKS-1",
        "source_file": meta.get("source_file"),
        "source_sha256": meta.get("source_sha256"),
        "total_size": offset,
        "total_sha256": total_h.hexdigest(),
        "chunk_size": chunk_size,
        "dims": meta.get("dims"),
        "tensors": tensors,
        "chunks": chunks,
    }


def verify(manifest_path: Path):
    man = json.loads(manifest_path.read_text())
    base = manifest_path.parent
    total_h = hashlib.sha256()
    payload = bytearray()
    for c in man["chunks"]:
        data = (base / c["file"]).read_bytes()
        if len(data) != c["size"] or hashlib.sha256(data).hexdigest() != c["sha256"]:
            raise ValueError(f"chunk mismatch: {c['file']}")
        total_h.update(data)
        payload += data
    if len(payload) != man["total_size"] or total_h.hexdigest() != man["total_sha256"]:
        raise ValueError("whole-payload hash mismatch")
    for t in man["tensors"]:
        seg = bytes(payload[t["offset"]:t["offset"] + t["length"]])
        if hashlib.sha256(seg).hexdigest() != t["sha256"]:
            raise ValueError(f"tensor mismatch: {t['name']}")
    print(f"[convert] verify OK: {len(man['chunks'])} chunks, {len(man['tensors'])} tensors, sha256={man['total_sha256'][:16]}...")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--input-dump", help="dump directory from dump_nnue.py")
    ap.add_argument("--output", help="chunk output directory")
    ap.add_argument("--chunk-size", type=int, default=1048576)
    ap.add_argument("--verify", metavar="MANIFEST", help="verify an existing manifest + chunks")
    args = ap.parse_args()
    if args.verify:
        verify(Path(args.verify))
        return 0
    if not args.input_dump or not args.output:
        ap.error("--input-dump and --output are required (or use --verify)")
    man = convert(Path(args.input_dump), Path(args.output), args.chunk_size)
    (Path(args.output) / "manifest.json").write_text(json.dumps(man, indent=2) + "\n")
    print(f"[convert] {len(man['chunks'])} chunks, {man['total_size']} bytes -> {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
