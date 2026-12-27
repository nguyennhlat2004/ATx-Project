# NNUE network research — Stockfish 19 (verified in this workspace)

Everything below was fetched/built locally during this run. Anything not fetched is marked NOT VERIFIED.

## Stockfish 19 identification

| Item | Value | How verified |
|---|---|---|
| Tag | `sf_19` | `git ls-remote https://github.com/official-stockfish/Stockfish.git refs/tags/sf_19` |
| Commit | `edb0d9db6731067ec50ce619ff372b463bc4dd5d` | clone `--branch sf_19`, `git rev-parse HEAD` |
| Default net macro | `#define EvalFileDefaultName "nn-1a298aa575a0.nnue"` | `src/evaluate.h:36` at tag (only 1 `EvalFile*` macro) |
| Net download | `https://tests.stockfishchess.org/api/nn/nn-1a298aa575a0.nnue` | HTTP 302 → `data.stockfishchess.org/nn/...`, downloaded twice |
| File size | 98,511,183 bytes | local `stat` |
| SHA-256 (full) | `1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2` | `sha256sum`; first 12 hex chars (`1a298aa575a0`) match the filename |
| Description in file | `Network trained with the https://github.com/official-stockfish/nnue-pytorch trainer.` | dump header |

## Candidate ranking (kept separate, per prompt Phase A5)

| Classification | Network | Evidence |
|---|---|---|
| BEST_OFFICIAL_DEFAULT | `nn-1a298aa575a0.nnue` | Default macro of release `sf_19`; single-net architecture (no dual big/small macros in `evaluate.h`) |
| BEST_TESTED_COMPATIBLE | `nn-1a298aa575a0.nnue` | Built Stockfish 19 from tag in this sandbox (`make ARCH=x86-64`), loaded the external file via UCI `EvalFile`, `eval` produced NNUE traces; reference values in `build/reference_evals.txt` |
| BEST_EXPERIMENTAL | — none evaluated — | No other candidate was benchmarked in this run; none is claimed |
| BEST_LUAU_FEASIBLE | — none proven — | Tensor decoding in Luau was unit-tested synthetically only; full inference is not implemented yet (see final report) |

Sources consulted: official-stockfish/Stockfish (tag `sf_19` clone), tests.stockfishchess.org NNUE API.
Fishtest is recorded as a source by `tools/discover_networks.py --include-fishtest`, but this tool does
not enumerate Fishtest candidate nets; no Elo/benchmark numbers are invented here.

## Architecture (from sf_19 source)

- Feature sets (`src/nnue/nnue_architecture.h`): `FullThreats` (59808 dims) + `PP_3Wide` pawn pairs
  (4560 dims) + `HalfKAv2_hm` PSQ (22528 dims) = **86896 input dimensions**
  (Stockfish itself prints `(86896, 1024, 32, 32, 1)`).
- Feature transformer: → `L1 = 1024` per perspective; PSQT with **8 buckets**; **8 layer stacks**.
- Head per stack: `fc_0` sparse affine 1024→32, pair activations (squared-clipped + clipped concat → 64),
  `fc_1` 64→32 (pair concat → 64), `fc_2` 128→1, plus skip `fc_0_out[30] - fc_0_out[31]`.
  Constants: `OutputScale = 16`, `WeightScaleBits = 6`, `HiddenOneVal = 128`, `FtMaxVal = 255`.
- Quantization/storage (`src/nnue/nnue_common.h`, layer headers):
  FT biases i16, threat/pair FT weights **i8 raw**, PSQ FT weights i16, all PSQT i32 —
  LEB128-compressed per tensor except threat/pair FT weights which are raw LE.
  Head layers: biases **i32**, weights **i8**.
- File size 98,511,183 B → logical dumped payload 115,114,528 B; **89,957,768 parameters**;
  55 tensors. All embedded hashes (network `0xA85B2205`, FT `0xCB685313`, arch `0x63337116` per stack)
  were recomputed from source formulas and matched the stored values; parsing ends exactly at EOF.

## License

Stockfish source at `sf_19` is GPL-3.0 (`Copying.txt`, file headers). The default `.nnue` is distributed
by the Stockfish project through tests.stockfishchess.org. **Before publishing converted chunks publicly,
re-verify the network file's redistribution terms** — converted chunks were later published into the target repo at the repo owner's instruction (commit `4c1bdb8beec4e6de88d5b977d540d0c7601c9a83`),
and that license re-verification remains the owner's responsibility.
