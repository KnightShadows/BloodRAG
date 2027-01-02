# Phase 4 Search Quality Evaluation

Evaluated with [`scripts/eval.ps1`](../scripts/eval.ps1) against [`eval/questions.json`](questions.json) (35 real questions across `src/`, `README.md`, and `package.blood`).

| Stage | Top-1 | Top-5 | Notes |
| --- | ---: | ---: | --- |
| Baseline | 23 / 35 (65.7%) | 32 / 35 (91.4%) | Initial ASCII-only tokenizer, no identifier splitting |
| + camelCase & snake_case split | 28 / 35 (80.0%) | 34 / 35 (97.1%) | Fixed `truncate_utf8` / `floor_char_boundary` miss and improved ranking |
| + Unicode tokens & long-line cap | **29 / 35 (82.9%)** | **34 / 35 (97.1%)** | Preserves UTF-8 word bytes (`>= 128`) and splits oversized single lines on char boundaries |

## Remaining Miss (1 / 35)
- `create update delete persistent task` → expected `src/tasks/store.blood`, got `README.md` and `src/mcp/tools.blood` (both mention those words frequently).

## Unseen Codebase Eval (20 Natural-Language Questions, No Tuning)

Evaluated with [`scripts/eval_unseen.ps1`](../scripts/eval_unseen.ps1) against [`eval/questions_unseen.json`](questions_unseen.json) over Blood's `pkg/mcp` package (**81 files, 1,460 chunks**), phrased as a developer would ask before seeing the code:

| Corpus | Files | Chunks | Top-1 | Top-5 |
| --- | ---: | ---: | ---: | ---: |
| `BloodRAG` (35 questions) | 10 | — | 29 / 35 (82.9%) | 34 / 35 (97.1%) |
| `pkg/mcp` (20 unseen questions) | 81 | 1,460 | **7 / 20 (35.0%)** | **13 / 20 (65.0%)** |

### Key Takeaway
Every single unseen miss happened when **multiple chunks from the same file** (especially `*_tests.blood` and `types.blood`) filled 2–4 of the 5 slots, crowding out the target implementation file. Adding per-source diversity (e.g. max 1–2 chunks per file in `top_k`) and mild test-file down-ranking are the highest-leverage next improvements for real-world code search.
