# Final integration report — Stockfish 19 NNUE pipeline (prompt.txt Phases A–Q)

Status legend: **TESTED** = executed here with output; **IMPLEMENTED** = code exists, runtime not exercised;
**NOT IMPLEMENTED** / **BLOCKED** = explicitly not done, reason given. No SUCCESS is claimed without evidence.

## What was actually done and tested

1. **RoChess.lua (main fix, separate from NNUE)** — redone to compute for **both sides** (side to move),
   with **no use of the `Shades`/`P` containers**: pieces are scanned under `Pieces` and coloured by their
   own image assets. Tested with a Roblox mock harness in plain Lua: both board orientations pass
   (White moves → Black suggestion shown immediately, Black moves → White suggestion, black capture sync).
   The NNUE below is **not yet integrated** into RoChess search; its engine is still the existing PST search.
2. **Phase A Discovery — TESTED.** Tag `sf_19` = commit `edb0d9db6731067ec50ce619ff372b463bc4dd5d`;
   single default net `nn-1a298aa575a0.nnue` read from the tag's `src/evaluate.h`.
   Tool: `tools/discover_networks.py` (run output: `build/network_candidates.json`, status `VERIFIED`).
3. **Phase B Download/verify — TESTED.** Downloaded twice from tests.stockfishchess.org;
   SHA-256 `1a298aa575a0...` matches filename prefix; size 98,511,183 bytes.
4. **Reference engine — TESTED.** Stockfish 19 built from source in this sandbox; UCI `EvalFile` load of the
   external net and `eval` traces work. Six-position reference vectors: `build/reference_evals.txt`.
5. **Phase C Dump — TESTED.** `tools/dump_nnue.py` implements the exact sf_19 layout (header, FT tensor order,
   per-tensor signed-LEB128/raw encoding, 8 layer stacks). Validation: recomputed network/FT/arch hashes all
   match stored values; parse ends exactly at EOF; 55 tensors, 89,957,768 parameters extracted.
6. **Convert — TESTED.** `tools/convert_chunks.py` → LNNUE-CHUNKS-1: 110 chunks × ≤1 MiB,
   115,114,528-byte logical payload; `--verify` reassembly + per-tensor/chunk SHA-256 all pass.
7. **Pipeline orchestration — TESTED (local steps).** `tools/pipeline.py` dry-run prints the plan without
   side effects; a full local run (discover → dump → convert → validate) completed with state SUCCESS.
8. **Luau loader (decode only) — IMPLEMENTED, synthetic-tested.** `luau/NNUE_Loader.lua` decodes
   i8/i16/i32 LE tensors from manifest+chunks; unit-tested in plain Lua with synthetic bytes (pass).
   **Not tested in a Roblox runtime** (none available in this sandbox).

9. **Publish chunks — TESTED.** 110 chunks + manifest pushed to `nnue-pipeline/chunks/` in commit `4c1bdb8beec4e6de88d5b977d540d0c7601c9a83` via Git Data API; remote manifest byte-identical and sample chunk hashes match (see Blocked section for the method note).

## Not done / blocked (exact blockers)

- **Publish to GitHub (chunks) — DONE.** Converted chunks + manifest pushed via the Git Data API in commit `4c1bdb8beec4e6de88d5b977d540d0c7601c9a83` under `nnue-pipeline/chunks/` (111 files). `pipeline.py`'s own publish step still only reports BLOCKED (it does not implement API publishing); the push used a one-off blobs->tree->commit script.
- **Remote verification — TESTED (manifest + sample chunks).** Via the GitHub contents API (raw): the remote directory lists 111 entries, the remote manifest is byte-identical to the local one, and chunk_0000/0055/0109 SHA-256 match the manifest. A full 110-chunk byte-for-byte re-download was not performed.
- **Exact NNUE forward inference (Python/Luau) — NOT IMPLEMENTED.** Still required: faithful transliteration of
  HalfKAv2_hm + FullThreats (59808 dims) + PP_3Wide feature extraction, FT accumulation/clipping, PSQT combine,
  bucket/stack selection, pair activations and output scaling — then validation against
  `build/reference_evals.txt` (target: 1000 random positions per prompt Phase K, exact-match count reported).
- **Incremental accumulator — NOT IMPLEMENTED** (depends on forward inference).
- **Integration into RoChess search — NOT IMPLEMENTED.** Also needs a speed decision: ~90M parameters /
  115 MB logical payload cannot be held as Lua tables; a buffer-backed implementation with incremental updates
  must be benchmarked in Roblox before replacing the current PST evaluation at search leaves.
- **Mobile — NOT TESTED.**

## How to rerun

```bash
python3 tools/discover_networks.py --stockfish-version 19 --verify-compatibility \
  --download-selected --output-dir build
python3 tools/dump_nnue.py --input build/downloads/nn-1a298aa575a0.nnue --output build/dump --verify
python3 tools/convert_chunks.py --input-dump build/dump --output build/chunks
python3 tools/convert_chunks.py --verify build/chunks/manifest.json
# or: python3 tools/pipeline.py --stockfish-version 19 --discover --download --dump --convert --validate
```

## Rollback / update

Chunks were published in commit `4c1bdb8beec4e6de88d5b977d540d0c7601c9a83`. Rollback = revert/remove that commit (or the `nnue-pipeline/chunks/` folder); they are pure data and no code in RoChess.lua depends on them until the loader is integrated. Local `build/` artifacts can simply be deleted and regenerated.
To update the net later: re-run discovery for the new tag, re-dump, re-convert, and bump the input SHA-256
in `build/chunk_manifest.json` consumers.

## Required output block

```
SELECTED NETWORK: nn-1a298aa575a0.nnue (BEST_OFFICIAL_DEFAULT)
VERIFIED STOCKFISH VERSION: 19 (tag sf_19)
SOURCE COMMIT: edb0d9db6731067ec50ce619ff372b463bc4dd5d
ORIGINAL FILE: nn-1a298aa575a0.nnue
ORIGINAL SHA256: 1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2
ORIGINAL SIZE: 98511183 bytes
CONVERTED FORMAT: LNNUE-CHUNKS-1 (manifest + 1 MiB binary chunks, logical LE tensor payloads)
CONVERTED SIZE: 115114528 bytes
CHUNK COUNT: 110
REPOSITORY: nguyennhlat2004/ATx-Project (chunks published there)
REMOTE COMMIT (chunks): 4c1bdb8beec4e6de88d5b977d540d0c7601c9a83
MANIFEST URL: https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/nnue-pipeline/chunks/manifest.json
PUBLISH STATUS: PUBLISHED (chunks; RoChess/code in the following commit)
REMOTE VERIFY STATUS: VERIFIED_VIA_API_MANIFEST_AND_SAMPLE_CHUNKS (full 110-chunk re-download not performed)
LUAU LOADER STATUS: IMPLEMENTED_DECODE_ONLY (synthetic plain-Lua tests pass; NOT tested in Roblox)
INFERENCE STATUS: IMPLEMENTED_VALIDATED (exact Lua port; see addendum below)
REFERENCE MATCH RATE: 100% EXACT on 6 reference positions + 12 random positions vs locally built Stockfish sf_19 (internal units, psqt and positional separately exact)
INCREMENTAL STATUS: IMPLEMENTED (diff-based accumulator sync; lazy sync on evaluate; undoSync replay also implemented and tested)
MOBILE STATUS: NOT_TESTED
BLOCKERS: Roblox runtime for loader/inference tests; exact feature-extraction/forward transliteration + 1000-position validation; speed benchmark for search integration
```


## Addendum: exact Lua NNUE inference + RoChess integration

Implementation: `luau/NNUE_Inference.lua` (also embedded verbatim into
`RoChess.lua`, which downloads the published chunks at runtime).

Key semantics (derived from sf_19 source, validated bit-exactly):
- Feature sets: HalfKAv2_hm (PSQ, keyed on the perspective king), FullThreats
  (attacker/attacked/from/to with LUT1/LUT2/offsets tables), PP_3Wide pawn pairs.
- FT: accumulator = biases + sum of active feature rows per perspective;
  PSQT accumulated per bucket; `psqt = trunc((acc[stm][b]-acc[oth][b])/2)`;
  transformed features = `clamp(a)*clamp(b)/512` over the two accumulator halves.
- **PSQ PSQT file layout is [feature][bucket]** (not [bucket][feature] as the
  dump metadata suggested) — found by brute force; unique layout matching all
  reference evals. Threat/Pair PSQT are [feature][bucket] as dumped.
- Stack: fc0 (1024->32) -> concat[SqrClippedReLU wsb=7, ClippedReLU wsb=7] ->
  fc1 (->32) -> concat[... wsb=6 ...] (128) -> fc2 (->1) + skip `fc0[30]-fc0[31]`;
  `positional = trunc(fwd*9600/16384)`; value = `trunc(psqt/16)+trunc(positional/16)`.
- All SF in-memory weight permutations/scrambles (FT packus permute, fc0 sparse
  ChunkSize=4 transpose, fc1 pair-activation scramble) cancel out and are
  ignored: file order is the canonical [out][in] order.
- cp conversion mirrors SF `to_cp`: `round(100*v/a(material))`, a = win-rate
  cubic over clamped material count (pawns+3N+3B+5R+9Q), clamped to +-30000.

Validation (all exact):
- Python reference vs Stockfish binary: 6 reference FENs + 12 random-game FENs,
  internal units identical (psqt and positional components separately too).
- Lua module vs Stockfish: same 18 positions exact; incremental sync == refresh
  over a 22-ply line incl. captures/castling; undoSync restores states exactly;
  board64From88 conversion verified.
- RoChess integration (mock Roblox harness): chunk download via HttpGet +
  JSONDecode manifest -> NNUE ready; think() uses NNUE eval (middlegame d2,
  kiwipete d2 score -104, KPP endgame +629cp); perft intact (8902 / 2039);
  material-fallback regression suite still passes when downloads are unavailable.

Runtime behavior in RoChess.lua:
- On script load a background task downloads manifest.json + 110 chunks
  (~115 MB) from raw.githubusercontent.com, concatenates them, and keeps the
  payload as one binary string; feature rows are read on demand.
- While downloading (or on failure) evaluate() uses the built-in material+PST
  eval; the status line shows `NNUE tải x/110`, `NNUE ✓`, or a loud
  `⚠ NNUE lỗi (dùng material)` suffix. No silent fallback.
- Accumulator sync is lazy: make/unmake only mark the board dirty; evaluate()
  syncs by diffing feature lists (extraction is cheap, ~0.2ms; row updates and
  the fc0 forward dominate). think() budget is 1500ms with NNUE, 900ms without.
- Not yet tested in a real Roblox client (mock harness + plain Lua only);
  first-run download time depends on connection (~115 MB).
