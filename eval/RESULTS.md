# Phase 4 Search Quality Evaluation

Evaluated with [`scripts/eval.ps1`](../scripts/eval.ps1) against [`eval/questions.json`](questions.json) (35 real questions across `src/`, `README.md`, and `package.blood`).

| Stage | Top-1 | Top-5 | Notes |
| --- | ---: | ---: | --- |
| Baseline | 23 / 35 (65.7%) | 32 / 35 (91.4%) | Initial ASCII-only tokenizer, no identifier splitting |
| + camelCase & snake_case split | 28 / 35 (80.0%) | 34 / 35 (97.1%) | Fixed `truncate_utf8` / `floor_char_boundary` miss and improved ranking |
| + Unicode tokens & long-line cap | **29 / 35 (82.9%)** | **34 / 35 (97.1%)** | Preserves UTF-8 word bytes (`>= 128`) and splits oversized single lines on char boundaries |

## Remaining Miss (1 / 35)
- `create update delete persistent task` → expected `src/tasks/store.blood`, got `README.md` and `src/mcp/tools.blood` (both mention those words frequently).
