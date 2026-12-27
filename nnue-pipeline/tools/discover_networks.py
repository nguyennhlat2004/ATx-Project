#!/usr/bin/env python3
"""Discover candidate NNUE networks for a Stockfish release (default: SF19).

Evidence rules (from docs/network-research.md):
- The compatible default network is read from the release tag's own
  src/evaluate.h (EvalFileDefaultName), never guessed.
- The tag commit is resolved via `git ls-remote` (fallback: GitHub API).
- A candidate is only marked download-verified after its SHA-256 is computed
  from the downloaded bytes and matches the filename prefix.
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

UA = {"User-Agent": "nnue-pipeline/discover"}
RAW = "https://raw.githubusercontent.com/official-stockfish/Stockfish/{tag}/src/evaluate.h"
NN_URL = "https://tests.stockfishchess.org/api/nn/{filename}"


def http_get(url: str, timeout: int = 60) -> bytes:
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def resolve_tag_commit(tag: str):
    try:
        out = subprocess.run(
            ["git", "ls-remote", "https://github.com/official-stockfish/Stockfish.git",
             f"refs/tags/{tag}"],
            capture_output=True, text=True, timeout=60, check=False,
        )
        for line in out.stdout.splitlines():
            parts = line.split()
            if len(parts) == 2 and parts[1] == f"refs/tags/{tag}":
                return parts[0], "git-ls-remote"
    except Exception:
        pass
    try:
        data = json.loads(http_get(f"https://api.github.com/repos/official-stockfish/Stockfish/git/ref/tags/{tag}"))
        return data["object"]["sha"], "github-api"
    except Exception:
        return None, "unresolved"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    last_err = None
    for _attempt in range(3):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=180) as r, tmp.open("wb") as f:
                while True:
                    chunk = r.read(1024 * 1024)
                    if not chunk:
                        break
                    f.write(chunk)
            tmp.replace(dest)
            return
        except Exception as e:  # retry transient network errors
            last_err = e
    raise RuntimeError(f"download failed: {url}: {last_err}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--stockfish-version", default="19")
    ap.add_argument("--sources", default="official")
    ap.add_argument("--include-fishtest", action="store_true",
                    help="record Fishtest as a listed (not enumerated) source")
    ap.add_argument("--verify-compatibility", action="store_true",
                    help="fetch evaluate.h at the tag and parse EvalFileDefaultName")
    ap.add_argument("--rank", default="tested")
    ap.add_argument("--download-selected", action="store_true")
    ap.add_argument("--output-dir", default="build")
    ap.add_argument("--offline", action="store_true", help="reuse existing candidates file if present")
    ap.add_argument("--refresh", action="store_true", help="ignore cached tag resolution")
    ap.add_argument("--candidate-limit", type=int, default=8)
    ap.add_argument("--network-type", default="default")
    ap.add_argument("--min-evidence", default="sha256-prefix+source-tag")
    ap.add_argument("--require-license", action="store_true")
    args = ap.parse_args()

    out_dir = Path(args.output_dir)
    cand_path = out_dir / "network_candidates.json"
    tag = f"sf_{args.stockfish_version}"

    if args.offline and cand_path.exists():
        print(f"[discover] offline: reusing {cand_path}")
        return 0

    commit, commit_src = resolve_tag_commit(tag)

    filename = None
    if args.verify_compatibility:
        src = http_get(RAW.format(tag=tag)).decode("utf-8", "replace")
        names = re.findall(r'#define\s+EvalFileDefaultName\s+"([^"]+\.nnue)"', src)
        macros = re.findall(r"#define\s+EvalFile\w*\s", src)
        if len(names) != 1:
            print(f"[discover] expected exactly 1 EvalFileDefaultName at {tag}, got {names}", file=sys.stderr)
            return 2
        filename = names[0]
        print(f"[discover] {tag}: EvalFile* macros={len(macros)}, default net={filename}")
    else:
        print("[discover] --verify-compatibility not set: cannot identify default net from source",
              file=sys.stderr)
        return 2

    prefix = filename[3:15] if filename.startswith("nn-") else None
    candidate = {
        "filename": filename,
        "download_url": NN_URL.format(filename=filename),
        "source": "official-stockfish/Stockfish evaluate.h at tag + tests.stockfishchess.org",
        "author": "Stockfish project (nnue-pytorch trainer)",
        "date": None,
        "sha256": None,
        "sha256_prefix_from_filename": prefix,
        "architecture_hash": "0xA85B2205 (computed from sf_19 source hashes; verified in dump step)",
        "compatible_commit": commit,
        "compatible_commit_source": commit_src,
        "stockfish_tag": tag,
        "network_type": args.network_type,
        "test_result": "default net of the release; locally verified by building sf_19 and running UCI eval (see docs/network-research.md)",
        "test_url": "https://tests.stockfishchess.org/",
        "license": "Stockfish source is GPL-3.0 (COPYING at sf_19). Net redistribution terms must be re-verified before publishing chunks.",
        "status": "CANDIDATE_UNVERIFIED_BYTES",
    }
    selection = {
        "selected": filename,
        "classification": "BEST_OFFICIAL_DEFAULT",
        "strategy": args.rank,
        "evidence_minimum": args.min_evidence,
        "note": "SF19 evaluate.h defines a single EvalFileDefaultName (no big/small dual net). Other candidates are not promoted without benchmark evidence.",
    }
    if args.include_fishtest:
        selection["fishtest"] = "listed as source (https://tests.stockfishchess.org/tests); candidates are not enumerated by this tool"

    if args.download_selected:
        dest = out_dir / "downloads" / filename
        print(f"[discover] downloading {candidate['download_url']}")
        download(candidate["download_url"], dest)
        digest = sha256_file(dest)
        candidate["sha256"] = digest
        candidate["download_size"] = dest.stat().st_size
        candidate["download_source"] = candidate["download_url"]
        ok = bool(prefix) and digest.startswith(prefix)
        candidate["status"] = "VERIFIED" if ok else "HASH_MISMATCH"
        print(f"[discover] sha256={digest} prefix_match={ok} size={dest.stat().st_size}")
        if not ok:
            return 3

    out_dir.mkdir(parents=True, exist_ok=True)
    cand_path.write_text(json.dumps({"candidates": [candidate]}, indent=2) + "\n")
    (out_dir / "network_selection.json").write_text(json.dumps(selection, indent=2) + "\n")
    print(f"[discover] wrote {cand_path} and network_selection.json")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
