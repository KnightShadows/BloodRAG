<p align="center">
  <img src="assets/logo.png" alt="BloodRAG logo" width="260" />
</p>

# blood_rag (v0.3.0 pre-release)

A fast, local-first **code & docs RAG + web extraction MCP server** written in [Blood](https://github.com/anomalyco/blood).

Plug it straight into any local AI client that supports MCP over **stdio** (Claude Code, Codex, LM Studio, Claude Desktop, Cursor, VS Code) — no API keys, no external vector database, and no background daemon required.

## 5-Minute Quick Start

1. **Get the binary** from [Releases](https://github.com/KnightShadows/BloodRAG/releases) (or [build from source](#build--test-fresh-clone)):
   - Linux: `blood_rag-linux-x86_64` (`chmod +x`)
   - Windows: `blood_rag-windows-x86_64.exe`
   - Verify its checksum against `SHA256SUMS.txt`.
2. **Generate your client config** using the downloaded binary:
   ```sh
   # Linux
   ./blood_rag-linux-x86_64 --print-config claude-code --index ./blood_rag_index.json
   # Windows (PowerShell)
   .\blood_rag-windows-x86_64.exe --print-config claude-code --index .\blood_rag_index.json
   # clients: claude-code | codex | lmstudio | claude-desktop | cursor | vscode | generic
   ```
3. **Paste it into your MCP client** and restart the client.
4. **Index a folder and search**:
   - *"Index `/path/to/my-project` with `rag_index_path`."*
   - *"Search my index for authentication middleware using `rag_search`."*

## What's Included

- **Local BM25 RAG**: Okapi BM25 ranking (`k1 = 1.2`, `b = 0.75`) with title boosting, exact-phrase bonus, `source_prefix` filtering, and line-aware overlapping chunking with 1-based line citations.
- **Web Extraction & Crawling**: Safe HTTP/HTTPS fetching (via system `curl` with direct argv execution — no shell, strict `http`/`https` scheme validation, redirect/size/timeout caps) plus a pure-Blood HTML-to-Markdown/text extractor (`<script>`/`<style>`/comment stripping, entity decoding, heading/list preservation, and same-origin link crawling).
- **Persistent Local Task Tracker**: Lightweight task store (`<index_path>.tasks.json`) so local AI agents can create, filter, update, and complete tasks across sessions.
- **Dual-Era MCP Support**: Built on Blood's first-party `mcp` + `mcp.stdio` packages (`2025-06-18`, `2025-11-25`, and `2026-07-28`).
- **Atomic Persistence**: Both the RAG index (`--index PATH` or `BLOOD_RAG_INDEX`, default `blood_rag_index.json`) and task store save atomically to disk.
- **Safety notes**:
  - `RagStore.save()` now uses an exclusive `O_CREAT | O_EXCL` lockfile (`<index_path>.lock`) with retry/backoff and atomic replacement. For heavy multi-process write workloads, separate `--index` files per client are still recommended.
  - Pass `--allow-dir DIR` (or set `BLOOD_RAG_ALLOW_DIRS`) to restrict `rag_index_path` to specific folders; without it, any path without `..` is accepted.
  - Web fetching resolves hostnames via `std.sys.Dns`, rejects every response containing a private/local/IPv6 address (blocking `127.0.0.1.nip.io`, etc.), and pins the validated public IPv4 with `curl --resolve` on every redirect hop to prevent DNS rebinding.

## MCP Tools (13)

### RAG Search & Indexing
| Tool | Purpose |
| --- | --- |
| `rag_search` | Search indexed chunks (`query`, optional `top_k`, `source_prefix`, `max_per_source` default `1` for diverse results; `0` = unlimited) with ranked scores and line citations. |
| `rag_index_text` | Index or replace raw text under a `source` ID (`source`, `text`, optional `title`, `chunk_size`, `overlap`). |
| `rag_index_path` | Index a local file or recursively index supported text/code/HTML files in a directory (skips `.git`, `node_modules`, `target`, `dist`, `build`, `.venv`, and files > 2 MiB). |
| `rag_list_sources` | List all indexed sources (files, notes, and URLs) with chunk and character counts. |
| `rag_remove_source` | Remove a source and all of its chunks. |
| `rag_clear` | Clear the entire index. |
| `rag_stats` | Show index path, source count, chunk count, unique terms, and total tokens. |

### Web Extraction
| Tool | Purpose |
| --- | --- |
| `rag_fetch_url` | Fetch an HTTP/HTTPS page and return clean extracted text/Markdown, title, and discovered links without modifying the index. |
| `rag_index_url` | Fetch an HTTP/HTTPS page (and optionally crawl same-origin links up to `max_pages`, max 25), extract clean text, and persist it into the RAG index. |

### Local AI Tasks
| Tool | Purpose |
| --- | --- |
| `task_create` | Create a persistent task (`title`, optional `notes`, `source`). |
| `task_list` | List tasks, optionally filtered by `status` (`todo`, `in_progress`, `done`). |
| `task_update` | Update a task's `status`, `title`, or `notes` by `id`. |
| `task_delete` | Delete a task by `id`. |

## Project Structure

```text
BloodRAG/
├── .github/workflows/ci.yml   # Linux & Windows CI (fetch, check, test, build)
├── src/
│   ├── main.blood             # Entry point, CLI flags, MCP stdio loop
│   ├── core/
│   │   ├── chunker.blood      # Tokenizer, stopwords, overlapping chunker
│   │   └── store.blood        # Persistent Okapi BM25 index store
│   ├── web/
│   │   ├── extract.blood      # HTML-to-text/Markdown extractor & URL validator
│   │   └── fetch.blood        # Safe curl-based HTTP/HTTPS fetcher
│   ├── tasks/
│   │   └── store.blood        # Persistent local task store
│   ├── mcp/
│   │   └── tools.blood        # MCP Catalog schemas & tool handlers
│   └── rag_tests.blood        # Test suite
├── package.blood              # Manifest (Blood 0.0.30, pinned git deps)
├── package.lock               # Verified dependency lockfile
├── AGENTS.md
├── LICENSE
└── README.md
```

## Benchmarks

Reproduce with [`scripts/bench.ps1`](scripts/bench.ps1) (Windows) or [`scripts/bench.sh`](scripts/bench.sh) (Linux/macOS) using `blood build blood_rag.main -o blood_rag.exe --offline` (synthetic ~150-byte Markdown files, one chunk per file, end-to-end via MCP stdio):

| Files | Cold Index | Re-index (Unchanged) | Cold Load + Search | Index Size |
| ---: | ---: | ---: | ---: | ---: |
| 100 | 158 ms | 21 ms | 14 ms | 0.08 MB |
| 1,000 | 200 ms | 96 ms | 30 ms | 0.81 MB |
| 10,000 | 3,307 ms | 1,173 ms | 112 ms | 8.19 MB |

## Search Quality (Phase 4)

Measured with [`scripts/eval.ps1`](scripts/eval.ps1) on 35 real questions ([`eval/questions.json`](eval/questions.json)) over this repository (`src/`, `README.md`, `package.blood`). Full notes in [`eval/RESULTS.md`](eval/RESULTS.md).

| Stage | Top-1 | Top-5 |
| --- | ---: | ---: |
| Baseline | 23 / 35 (65.7%) | 32 / 35 (91.4%) |
| + camelCase & snake_case split | 28 / 35 (80.0%) | 34 / 35 (97.1%) |
| + Unicode tokens & long-line cap | 29 / 35 (82.9%) | 34 / 35 (97.1%) |
| + per-source diversity (`max_per_source: 1`) | **30 / 35 (85.7%)** | **35 / 35 (100.0%)** |

On an unseen 20-question eval over Blood's `pkg/mcp` (81 files, 1,460 chunks, no tuning): **7 / 20 (35.0%) Top-1**, **14 / 20 (70.0%) Top-5**.

## Requirements

- **Blood `0.0.30`** (pinned in [package.blood](package.blood))
- **Git** (used by `blood pkg fetch` to download pinned `mcp`, `mcp.stdio`, and `jsonrpc` dependencies from `https://github.com/anomalyco/blood.git` at commit `8704d0f49fabf3baf8a403126b4621591b710abd`, locked in `package.lock`)
- **`curl`** on `PATH` (used by `rag_fetch_url` and `rag_index_url` with native OS TLS; preinstalled on Windows 10/11, macOS, and most Linux distributions)
- **Linux**: **Clang 16+** (required for linking tests and binaries)
- **macOS**: **Xcode Command Line Tools** (`xcode-select --install`)
- **Windows**: LLVM (`clang.exe` + `lld-link.exe`, e.g. `C:\Program Files\LLVM\bin`) and Visual Studio Build Tools C++ workload (MSVC CRT + Windows SDK)

## Build & Test (Fresh Clone)

### Linux / macOS
```sh
git clone https://github.com/KnightShadows/BloodRAG.git
cd BloodRAG
blood pkg fetch
blood check --offline
blood test --offline
blood build blood_rag.main -o blood_rag --offline
```

### Windows (PowerShell)
If `C:\Program Files\LLVM\bin` is not already first on `PATH` (or you use VS Build Tools 18 without an `x64 Native Tools Command Prompt`), set `PATH` and `LIB` first:
```powershell
git clone https://github.com/KnightShadows/BloodRAG.git
cd BloodRAG
$env:PATH = "C:\Program Files\LLVM\bin;" + $env:PATH
$env:LIB = "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Tools\MSVC\14.52.37025\lib\x64;C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um\x64;C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\ucrt\x64"
blood pkg fetch
blood check --offline
blood test --offline
blood build blood_rag.main -o blood_rag.exe --offline
```

## Use with Any AI Client (MCP stdio)

`blood_rag` speaks standard **MCP over stdio** (`2025-06-18`, `2025-11-25`, and `2026-07-28`), so it works out of the box with **any** MCP-compatible AI client. You can set the index file via `--index <path>` or the `BLOOD_RAG_INDEX` environment variable.

### Claude Code
```sh
claude mcp add blood_rag -- /path/to/blood_rag --index /path/to/blood_rag_index.json
```
Or add a `.mcp.json` in your project root:
```json
{
  "mcpServers": {
    "blood_rag": {
      "command": "/path/to/blood_rag",
      "args": ["--index", "/path/to/blood_rag_index.json"]
    }
  }
}
```

### OpenAI Codex CLI (`~/.codex/config.toml`)
```toml
[mcp_servers.blood_rag]
command = "/path/to/blood_rag"
args = ["--index", "/path/to/blood_rag_index.json"]
```

### LM Studio (`mcp.json`)
In LM Studio go to **Program → Install → Edit mcp.json** and add:
```json
{
  "mcpServers": {
    "blood_rag": {
      "command": "/path/to/blood_rag",
      "args": ["--index", "/path/to/blood_rag_index.json"]
    }
  }
}
```

### Claude Desktop (`claude_desktop_config.json`)
```json
{
  "mcpServers": {
    "blood_rag": {
      "command": "/path/to/blood_rag",
      "args": ["--index", "/path/to/blood_rag_index.json"]
    }
  }
}
```

### Cursor (`.cursor/mcp.json`)
```json
{
  "mcpServers": {
    "blood_rag": {
      "command": "/path/to/blood_rag",
      "args": ["--index", "/path/to/blood_rag_index.json"]
    }
  }
}
```

### VS Code / GitHub Copilot (`.vscode/mcp.json`)
```json
{
  "servers": {
    "blood_rag": {
      "type": "stdio",
      "command": "/path/to/blood_rag",
      "args": ["--index", "/path/to/blood_rag_index.json"]
    }
  }
}
```

### Any Other MCP Client (Generic stdio)
- **Transport**: `stdio`
- **Command**: `/path/to/blood_rag` (or `blood_rag.exe` on Windows)
- **Args**: `["--index", "/path/to/blood_rag_index.json"]`
- **Optional env**: `BLOOD_RAG_INDEX=/path/to/blood_rag_index.json`

## Use Cases

### 1. Local Codebase & Docs Assistant
Index a project folder once and ask your local AI questions grounded in your actual source files and line numbers — no cloud uploads required.
- *"Index `C:/projects/my-app` using `rag_index_path`."*
- *"Search my index for how authentication middleware validates tokens."*
- The AI gets ranked snippets with exact file paths and `start_line`/`end_line` citations.

### 2. Web Research & Live Documentation Crawling
Pull fresh documentation or articles straight into your local AI's memory (or read a single page on the fly without saving it).
- **Quick read**: *"Use `rag_fetch_url` to read `https://example.com/guide` and summarize the setup steps."*
- **Deep index**: *"Use `rag_index_url` on `https://example.com/docs` with `max_pages: 10`, then answer how configuration overrides work."*

### 3. Research + Task Tracking Workflow
Combine web/local RAG with persistent tasks so your AI can plan, track, and resume multi-step work across sessions.
- *"Search my indexed docs for deprecated APIs and call `task_create` for each migration item."*
- *"Show me all `todo` tasks with `task_list`, and mark task 1 as `done` once we fix it."*

### 4. Personal Knowledge Base & Notes
Save notes, meeting summaries, or reference snippets directly with `rag_index_text`, filter searches by `source_prefix` (e.g. `notes/` vs `docs/`), and keep everything in one portable JSON index file.

### 5. Offline HTML Archive & Manual Search
Point `rag_index_path` at saved `.html`/`.htm` documentation exports — `blood_rag` strips scripts/styles/boilerplate automatically and indexes clean searchable text.

