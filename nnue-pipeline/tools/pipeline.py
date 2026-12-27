#!/usr/bin/env python3
"""End-to-end NNUE pipeline orchestrator (discover -> download -> dump -> convert -> validate -> publish).

Publish/remote-verify require GITHUB_TOKEN in the environment (never stored in
config/logs). Without it those steps are marked BLOCKED, not faked.
"""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
STEPS = ["discovery", "selection", "download", "dump", "conversion", "validation", "publication", "remote_verification"]


def run(cmd, cwd=None):
    print("[pipeline] $", " ".join(cmd), flush=True)
    r = subprocess.run(cmd, cwd=cwd)
    return r.returncode == 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--stockfish-version", default="19")
    ap.add_argument("--discover", action="store_true")
    ap.add_argument("--select", default=None)
    ap.add_argument("--download", action="store_true")
    ap.add_argument("--dump", action="store_true")
    ap.add_argument("--convert", action="store_true")
    ap.add_argument("--validate", action="store_true")
    ap.add_argument("--publish", default=None, help="github (requires GITHUB_TOKEN env)")
    ap.add_argument("--verify-remote", action="store_true")
    ap.add_argument("--workdir", default="build")
    ap.add_argument("--input-net", default=None, help="skip download, use this .nnue file")
    ap.add_argument("--resume", action="store_true")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--from-step", default=None, choices=STEPS)
    ap.add_argument("--until-step", default=None, choices=STEPS)
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    work = Path(args.workdir)
    tag = f"sf_{args.stockfish_version}"
    net_name = "nn-1a298aa575a0.nnue" if args.stockfish_version == "19" else None

    def wanted(step):
        if args.from_step and STEPS.index(step) < STEPS.index(args.from_step):
            return False
        if args.until_step and STEPS.index(step) > STEPS.index(args.until_step):
            return False
        return {
            "discovery": args.discover or args.download or args.dump or args.convert or args.validate,
            "selection": args.discover or args.download or args.dump or args.convert or args.validate,
            "download": args.download,
            "dump": args.dump,
            "conversion": args.convert,
            "validation": args.validate,
            "publication": bool(args.publish),
            "remote_verification": args.verify_remote,
        }[step]

    plan = [s for s in STEPS if wanted(s)]
    if args.dry_run:
        print(f"[pipeline] dry-run plan (stockfish {tag}, workdir={work}):")
        for s in plan:
            print(f"  - {s}")
        print(f"[pipeline] publish requires GITHUB_TOKEN env: {'set' if os.environ.get('GITHUB_TOKEN') else 'NOT SET (would be BLOCKED)'}")
        print("[pipeline] dry-run: no files created, no network access")
        return 0

    state_path = work / "pipeline_state.json"
    state = {s: "PENDING" for s in STEPS}
    if state_path.exists() and args.resume and not args.force:
        try:
            state.update(json.loads(state_path.read_text()))
        except Exception:
            pass
    work.mkdir(parents=True, exist_ok=True)

    def save():
        state_path.write_text(json.dumps(state, indent=2) + "\n")

    def mark(step, val):
        state[step] = val
        save()
        print(f"[pipeline] {step} = {val}")

    net_path = Path(args.input_net) if args.input_net else work / "downloads" / (net_name or "model.nnue")
    ok_all = True
    for step in plan:
        if state.get(step) == "SUCCESS" and args.resume and not args.force:
            print(f"[pipeline] skip {step} (resume: already SUCCESS)")
            continue
        mark(step, "RUNNING")
        ok = True
        if step == "discovery":
            ok = run([sys.executable, str(TOOLS / "discover_networks.py"),
                      "--stockfish-version", args.stockfish_version,
                      "--verify-compatibility", "--include-fishtest",
                      "--output-dir", str(work)] + (["--download-selected"] if args.download and not args.input_net else []))
            if ok:
                mark("discovery", "SUCCESS")
                mark("selection", "SUCCESS")
            if args.download and not args.input_net:
                mark("download", "SUCCESS" if ok else "FAILED")
                continue
        elif step == "download":
            if args.input_net:
                print(f"[pipeline] using provided net: {net_path}")
            else:
                ok = run([sys.executable, str(TOOLS / "discover_networks.py"),
                          "--stockfish-version", args.stockfish_version,
                          "--verify-compatibility", "--download-selected",
                          "--output-dir", str(work)])
        elif step == "dump":
            ok = run([sys.executable, str(TOOLS / "dump_nnue.py"),
                      "--input", str(net_path), "--output", str(work / "dump"), "--verify"])
        elif step == "conversion":
            ok = run([sys.executable, str(TOOLS / "convert_chunks.py"),
                      "--input-dump", str(work / "dump"), "--output", str(work / "chunks")])
        elif step == "validation":
            ok = run([sys.executable, str(TOOLS / "convert_chunks.py"),
                      "--verify", str(work / "chunks" / "manifest.json")])
        elif step in ("publication", "remote_verification"):
            if not os.environ.get("GITHUB_TOKEN"):
                mark(step, "BLOCKED")
                print(f"[pipeline] BLOCKED: {step} needs GITHUB_TOKEN (fine-grained, Contents read/write on the target repo)")
                ok_all = False
                continue
            mark(step, "BLOCKED")
            print(f"[pipeline] BLOCKED: {step} via GitHub API is not implemented in this codebase yet")
            ok_all = False
            continue
        mark(step, "SUCCESS" if ok else "FAILED")
        ok_all = ok_all and ok
        if not ok:
            break
    print(f"[pipeline] done ok={ok_all} state={state}")
    return 0 if ok_all else 1


if __name__ == "__main__":
    raise SystemExit(main())
