# NNUE pipeline (Stockfish 19) — workspace piece

Real, verified pieces from the `prompt.txt` mission. Read `docs/final-integration-report.md`
for what is TESTED vs BLOCKED — chunks are published and in-Roblox inference is **not** done yet.

| Path | What |
|---|---|
| `tools/discover_networks.py` | Finds the sf_19 default net from the tag's `evaluate.h`, optionally downloads + SHA-256-verifies it |
| `tools/dump_nnue.py` | Parses the real `.nnue` layout (LEB128/raw tensors, hash-checked) into tensor `.bin` files + `metadata.json` |
| `tools/convert_chunks.py` | Packs tensor payloads into ≤1 MiB chunks + `manifest.json` (LNNUE-CHUNKS-1), with `--verify` |
| `tools/pipeline.py` | Orchestrator with state file + `--dry-run`; publish step reports BLOCKED without a token |
| `luau/NNUE_Loader.lua` | Manifest/chunk loader + LE integer decoding (synthetic-tested; not yet Roblox-tested, no inference) |
| `build/network_candidates.json` | Verified candidate record (sha256, size, commit) |
| `build/metadata.json` | Dump metadata for all 55 tensors |
| `build/chunk_manifest.json` | Chunk manifest for the converted 115,114,528-byte payload (110 chunks) |
| `build/reference_evals.txt` | `eval` output of locally built Stockfish 19 for 6 positions (validation targets) |
| `docs/network-research.md` | Verified research: tag, net, architecture, hashes, license notes |
| `docs/final-integration-report.md` | Phase-O report with honest TESTED/BLOCKED statuses |

Quick rerun: see the commands in `docs/final-integration-report.md`. Tensor/chunk binaries
(115 MB) are generated on demand by the tools and are not stored in this workspace.
