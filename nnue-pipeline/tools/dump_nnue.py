#!/usr/bin/env python3
"""Dump real Stockfish 19 NNUE parameters following the sf_19 source layout.

Layout derived from (tag sf_19, commit edb0d9db6731067ec50ce619ff372b463bc4dd5d):
  src/nnue/network.cpp            header (Version, hash, description), read order
  src/nnue/nnue_feature_transformer.h  FT tensor order + permute-on-load (logiical file order here)
  src/nnue/nnue_common.h          types, signed-LEB128 reader, Version=0x6A448AFA
  src/nnue/nnue_architecture.h    L1=1024, L2=32, L3=32, PSQTBuckets=8, LayerStacks=8
  src/nnue/layers/*.h             Affine* biases i32, weights i8; activations read nothing
  src/nnue/features/*.h           Threat=59808, Pair=4560, PSQ=22528 input dims

Validation performed: file Version, whole-network hash, FT hash and every
layer-stack hash are recomputed from the source formulas and compared with
the values stored in the file; parsing must end exactly at EOF.
"""
import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

import numpy as np

MASK = 0xFFFFFFFF
VERSION = 0x6A448AFA
LEB_MAGIC = b"COMPRESSED_LEB128"

L1 = 1024          # HalfDimensions / TransformedFeatureDimensions
PSQT_BUCKETS = 8
LAYER_STACKS = 8
THREAT_DIM = 59808
PAIR_DIM = 4560    # 96*95/2
PSQ_DIM = 22528    # 64 * (11*64) / 2
FC0_OUT = 32
FC1_OUT = 32
FC2_IN = 128       # FC0_OUT*2 + FC1_OUT*2


def u(x):
    return x & MASK


def rotl1(x):
    return u((x << 1) | (x >> 31))


def ft_hash():
    h = 0
    for c in (0x2E6B9D04, 0x86F2B1DD, 0x7F234CB8):  # Threat, Pair, PSQ feature hashes
        h = u(rotl1(h) ^ c)
    return u(h ^ (L1 * 2))


def _fc_hash(prev, out_dim):
    v = u(0xCC03DAE4 + out_dim)
    v = u(v ^ (prev >> 1))
    v = u(v ^ u(prev << 31))
    return v


def arch_hash():
    h = u(0xEC42E90D ^ (L1 * 2))
    h = _fc_hash(h, FC0_OUT)
    h = u(0x538D24C7 + h)       # ClippedReLU hash
    h = _fc_hash(h, FC1_OUT)
    h = u(0x538D24C7 + h)       # ClippedReLU hash
    h = _fc_hash(h, 1)
    return h


def _decode_block(payload: bytes):
    """Decode one block of complete signed-LEB128 values -> int64 array (exact: |v| < 2^53)."""
    arr = np.frombuffer(payload, dtype=np.uint8)
    ends = np.flatnonzero((arr & 0x80) == 0)
    count = len(ends)
    starts = np.empty(count, dtype=np.int64)
    starts[0] = 0
    if count > 1:
        starts[1:] = ends[:-1] + 1
    counts = np.diff(np.concatenate(([-1], ends))).astype(np.int64)
    vid = np.repeat(np.arange(count), counts)
    shifts = ((np.arange(arr.size) - starts[vid]) * 7).astype(np.uint64)
    # bincount sums are exact here: every partial sum is an integer < 2^53, exactly representable in float64.
    out = np.bincount(vid, weights=((arr.astype(np.uint64) & 0x7F) << shifts).astype(np.float64), minlength=count)
    out_i = out.astype(np.int64)
    final_byte = arr[ends].astype(np.uint64)
    total_bits = (counts * 7).astype(np.uint64)
    neg = (final_byte & 0x40) != 0
    out_i = np.where(neg, out_i - (np.int64(1) << total_bits.astype(np.int64)), out_i)
    return out_i


def decode_signed_leb128(payload: bytes, count: int, np_dtype: str) -> np.ndarray:
    """Chunked signed LEB128 decode -> array of dtype np_dtype (wraps like C casts)."""
    BLOCK = 4 * 1024 * 1024
    parts = []
    pos = 0
    produced = 0
    while pos < len(payload):
        end = min(pos + BLOCK, len(payload))
        while end > pos and (payload[end - 1] & 0x80):
            end -= 1
        if end == pos:
            raise ValueError("LEB block boundary inside a value")
        vals = _decode_block(payload[pos:end])
        parts.append(vals.astype(np_dtype))
        produced += len(vals)
        pos = end
    if produced != count:
        raise ValueError(f"LEB count mismatch: decoded {produced} values, expected {count}")
    return np.concatenate(parts) if parts else np.empty(0, dtype=np_dtype)


class Reader:
    def __init__(self, data: bytes):
        self.data = data
        self.pos = 0
        self.tensors = []

    def read(self, n):
        b = self.data[self.pos:self.pos + n]
        if len(b) != n:
            raise ValueError(f"unexpected EOF at {self.pos} (wanted {n})")
        self.pos += n
        return b

    def u32(self):
        return struct.unpack("<I", self.read(4))[0]

    def record(self, name, dtype, shape, src_off, src_len, payload_le: bytes):
        self.tensors.append({
            "name": name,
            "dtype": dtype,
            "shape": shape,
            "elements": int(np.prod(shape)) if shape else 0,
            "source_offset": src_off,
            "source_length": src_len,
            "logical_bytes": len(payload_le),
            "sha256": hashlib.sha256(payload_le).hexdigest(),
            "_payload": payload_le,
        })

    def leb(self, name, dtype, shape):
        off = self.pos
        magic = self.read(len(LEB_MAGIC))
        if magic != LEB_MAGIC:
            raise ValueError(f"{name}: bad LEB magic {magic!r} at {off}")
        nbytes = self.u32()
        payload = self.read(nbytes)
        count = int(np.prod(shape))
        np_dtype = {"int16": "<i2", "int32": "<i4"}[dtype]
        vals = decode_signed_leb128(payload, count, np_dtype)
        payload_le = vals.tobytes()
        self.record(name, dtype, shape, off, len(LEB_MAGIC) + 4 + nbytes, payload_le)

    def raw(self, name, dtype, shape):
        off = self.pos
        count = int(np.prod(shape))
        size = {"int8": 1, "int16": 2, "int32": 4}[dtype]
        payload = self.read(count * size)
        self.record(name, dtype, shape, off, len(payload), payload)


def dump(data: bytes):
    r = Reader(data)
    version = r.u32()
    net_hash_stored = r.u32()
    desc_size = r.u32()
    desc = r.read(desc_size).decode("utf-8", "replace")
    if version != VERSION:
        raise ValueError(f"version mismatch: 0x{version:08X} != 0x{VERSION:08X}")
    expected_net = u(ft_hash() ^ arch_hash())
    if net_hash_stored != expected_net:
        raise ValueError(f"network hash mismatch: stored 0x{net_hash_stored:08X} computed 0x{expected_net:08X}")

    ft_stored = r.u32()
    if ft_stored != ft_hash():
        raise ValueError(f"FT hash mismatch: stored 0x{ft_stored:08X} computed 0x{ft_hash():08X}")

    # FeatureTransformer::read_parameters (file/logical order; runtime permutation is NOT applied here)
    r.leb("ft.biases", "int16", [L1])
    r.raw("ft.threat_weights", "int8", [THREAT_DIM, L1])
    r.leb("ft.threat_psqt", "int32", [THREAT_DIM, PSQT_BUCKETS])
    r.raw("ft.pair_weights", "int8", [PAIR_DIM, L1])
    r.leb("ft.pair_psqt", "int32", [PAIR_DIM, PSQT_BUCKETS])
    r.leb("ft.psq_weights", "int16", [PSQ_DIM, L1])
    r.leb("ft.psqt", "int32", [PSQT_BUCKETS, PSQ_DIM])

    ah = arch_hash()
    for s in range(LAYER_STACKS):
        stored = r.u32()
        if stored != ah:
            raise ValueError(f"stack {s} arch hash mismatch: 0x{stored:08X} != 0x{ah:08X}")
        p = f"stack{s}."
        r.raw(p + "fc0.biases", "int32", [FC0_OUT])
        r.raw(p + "fc0.weights", "int8", [FC0_OUT, L1])
        # ac_sqr_0 / ac_0 read no bytes
        r.raw(p + "fc1.biases", "int32", [FC1_OUT])
        r.raw(p + "fc1.weights", "int8", [FC1_OUT, FC0_OUT * 2])
        # ac_sqr_1 / ac_1 read no bytes
        r.raw(p + "fc2.biases", "int32", [1])
        r.raw(p + "fc2.weights", "int8", [1, FC2_IN])

    if r.pos != len(data):
        raise ValueError(f"trailing bytes: pos={r.pos} size={len(data)}")
    meta = {
        "description": desc,
        "version": f"0x{version:08X}",
        "network_hash_stored": f"0x{net_hash_stored:08X}",
        "network_hash_computed": f"0x{expected_net:08X}",
        "ft_hash": f"0x{ft_hash():08X}",
        "arch_hash": f"0x{ah:08X}",
        "input_dimensions": PSQ_DIM + THREAT_DIM + PAIR_DIM,
        "dims": {"psq": PSQ_DIM, "threat": THREAT_DIM, "pair": PAIR_DIM,
                 "L1": L1, "fc0_out": FC0_OUT, "fc1_out": FC1_OUT,
                 "psqt_buckets": PSQT_BUCKETS, "layer_stacks": LAYER_STACKS},
        "note": "Tensor payloads are logical (decompressed) little-endian bytes in file order. "
                "Stockfish permutes some FT weights in memory after loading for SIMD; that runtime permutation is intentionally not applied.",
        "tensors": [{k: v for k, v in t.items() if not k.startswith("_")} for t in r.tensors],
    }
    return meta, r.tensors


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--input", required=True, help="original .nnue file")
    ap.add_argument("--output", required=True, help="dump output directory")
    ap.add_argument("--verify", action="store_true", help="hash checks are always performed; flag kept for pipeline symmetry")
    args = ap.parse_args()

    src = Path(args.input)
    data = src.read_bytes()
    meta, tensors = dump(data)
    out = Path(args.output)
    (out / "tensors").mkdir(parents=True, exist_ok=True)
    for t in tensors:
        fn = out / "tensors" / (t["name"].replace(".", "_") + ".bin")
        fn.write_bytes(t["_payload"])
    meta["source_file"] = src.name
    meta["source_size"] = len(data)
    meta["source_sha256"] = hashlib.sha256(data).hexdigest()
    meta["total_parameters"] = sum(t["elements"] for t in tensors)
    (out / "metadata.json").write_text(json.dumps(meta, indent=2) + "\n")
    checksums = {t["name"]: t["sha256"] for t in tensors}
    (out / "checksums.json").write_text(json.dumps(checksums, indent=2) + "\n")
    report = [
        "# Extraction report",
        "",
        f"- source: `{src.name}` ({len(data)} bytes, sha256 `{meta['source_sha256']}`)",
        f"- description: {meta['description']}",
        f"- version/hash verified: {meta['version']} / {meta['network_hash_stored']}",
        f"- tensors: {len(tensors)}, total parameters: {meta['total_parameters']}",
        f"- parse ended exactly at EOF: True",
        "",
        "All stored hashes (network, feature transformer, 8 layer stacks) matched values recomputed from the sf_19 source formulas.",
    ]
    (out / "extraction_report.md").write_text("\n".join(report) + "\n")
    print(f"[dump] {src.name}: {len(tensors)} tensors, {meta['total_parameters']} params -> {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
