# Search Quality Evaluation

## 1. Repository Eval (35 Questions)

Evaluated with [`scripts/eval.py`](../scripts/eval.py) against [`eval/questions.json`](questions.json) (35 real questions across `src/`, `README.md`, and `package.blood`).

| Stage | Top-1 | Top-5 | Notes |
| --- | ---: | ---: | --- |
| Baseline | 23 / 35 (65.7%) | 32 / 35 (91.4%) | Initial ASCII-only tokenizer, no identifier splitting |
| + camelCase & snake_case split | 28 / 35 (80.0%) | 34 / 35 (97.1%) | Fixed `truncate_utf8` / `floor_char_boundary` miss and improved ranking |
| + Unicode tokens & long-line cap | 29 / 35 (82.9%) | 34 / 35 (97.1%) | Preserves UTF-8 word chars, separates Unicode punctuation, splits oversized lines |
| + per-source diversity (`max_per_source: 1`, v0.3.0 snapshot) | 30 / 35 (85.7%) | 35 / 35 (100.0%) | Prevents one large file from crowding out other matching files |
| Current codebase (v1.0.5, cross-platform eval) | **27 / 35 (77.1%)** | **35 / 35 (100.0%)** | Matches v1.0.0 on the same expanded codebase (27/35, 35/35) |

## 2. Unseen Codebase Eval (20 Natural-Language Questions, No Tuning)

Evaluated with [`scripts/eval.py`](../scripts/eval.py) (`--target <path>/pkg/mcp`) against [`eval/questions_unseen.json`](questions_unseen.json) over Blood's `pkg/mcp` package (**81 files, 1,460 chunks**), phrased as a developer would ask before seeing the code:

| Stage | Top-1 | Top-5 |
| --- | ---: | ---: |
| Before per-source diversity | 7 / 20 (35.0%) | 13 / 20 (65.0%) |
| + per-source diversity (`max_per_source: 1`, v1.0.0) | 7 / 20 (35.0%) | 14 / 20 (70.0%) |
| Current (v1.0.5, relative-path titles) | **6 / 20 (30.0%)** | **14 / 20 (70.0%)** |

### Next Opportunity
Several unseen misses still rank `*_tests.blood` and `README.md` ahead of the implementation file (e.g. `session_tests.blood` vs `session.blood`). Optional test-file de-prioritization in code search mode can lift this further.
