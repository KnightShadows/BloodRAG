# Changelog

All notable changes to `blood_rag` are documented here.

## v1.0.6

### Fixed
- **Create missing parent directory in `acquire_lock()`**: `--index new/sub/index.json` no longer fails with "No such file or directory".
- **Preserve indentation on plain-text fetches**: `extract_fetch_result()` no longer strips leading spaces from non-HTML responses (e.g. `.py`, YAML, JSON).
- **Bare `<` in HTML**: `extract_html()` only treats `<` as a tag when followed by an ASCII letter, `/`, `!`, or `?` (`<p>if a < b then stop</p>` keeps "then stop").
- **Remove stale chunks for oversized (> 2 MiB) files**: `rag_index_path` now deletes previously indexed sources that grew past `MAX_FILE_BYTES`.
- **Report `truncated` on `max_files`**: `IndexPathResponse` now includes `truncated: bool` when `max_files` stops collection.
- **Normalize source paths**: `rag_index_path` normalizes `./` and backslashes so relative duplicates don't create duplicate entries.
- **Skip common secret filenames**: `is_supported_file()` now rejects `secrets.json`, `credentials.json`, `auth.json`, `token.json`, `secrets.yaml`/`yml`/`toml`, `.env.*`, `.npmrc`, `.pypirc`, `.netrc`, `id_rsa`, `id_ed25519`, `.pem`, `.key`, `.p12`, and `.pfx`.

## v1.0.5

### Fixed
- **Bump `INDEX_VERSION` from `4` to `5`**: forces existing v1.0.3/v1.0.4 indexes to re-index with relative-path titles, full UTF-8 HTML entity decoding, and preserved `<pre>` indentation. Users upgrading should re-run `rag_index_path` (and re-fetch any indexed URLs).
- **Preserve `<pre>` indentation across `<br>` / `<div>` breaks**: emits the preserve sentinel after tag-inserted newlines while inside `<pre>` blocks.

## v1.0.4

### Fixed
- **`task_list` freshness**: reloads tasks from disk before listing so tasks created by other clients appear immediately.
- **Full UTF-8 HTML entity decoding**: decodes arbitrary Unicode numeric references (`&#233;` → `é`, `&#2453;` → `ক`, etc.) and common named Latin-1 entities (`&eacute;`, `&ntilde;`, `&euro;`, etc.).
- **Preserve `<pre>` indentation**: keeps exact leading spaces inside `<pre>` code blocks so Python/YAML/code docs remain intact.
- **Relative path titles**: `rag_index_path` now titles files with their path relative to the indexed directory (or basename for single files) so parent folder names no longer bias BM25 ranking.

## v1.0.3

### Fixed
- **Stale unchanged check after `rag_clear`**: `rag_index_path` now refreshes from disk via `reload_if_changed()` before checking unchanged files (and still reloads unconditionally under the lock before applying).
- **`rag_list_sources` and `rag_stats` freshness**: both now call `reload_if_changed()` so concurrent clients see newly added/removed documents.
- **Fast search reloads**: `RagStore.reload_if_changed()` tracks `(last_disk_size, last_disk_mtime_ns)` and skips JSON decoding when the index file on disk hasn't changed.
- **Eliminated quadratic re-indexing**: added `RagStore.remove_sources_batch()` and `RagStore.append_text()` so `rag_index_path` removes all updated/deleted sources in a single O(N) pass instead of copying arrays per file.

## v1.0.2

### Fixed
- **`rag_index_url` reload under lock**: crawls all pages without holding the lock, then locks, reloads from disk, applies pages, and saves.
- **Short lock hold on `rag_index_path`**: reads, stats, and cleans HTML files before acquiring the lock; holds the lock only for reload + apply + save. Raised stale-lock threshold from 30 s to 120 s and improved busy-lock error message.
- **`is_supported_file` basename fix**: checks leaf filename so `path/to/Makefile`, `C:/repo/LICENSE`, `dir/Dockerfile`, and `dir/README` work when indexed directly.
- **Symlink check scope**: `has_symlink_below_allowed()` runs only when `--allow-dir` is set and checks only components below the allowed root (avoids rejecting `/tmp` on macOS).
- **`rag_search` freshness**: reloads from disk before searching so concurrent clients see newly indexed documents.

## v1.0.1

### Fixed
- **Lost writes between clients**: mutating `RagStore` and `TaskStore` tool calls now acquire the exclusive lockfile, reload from disk, apply the change, and save under the lock. Added `TaskStore` locking using the shared `acquire_lock()`.
- **Symlink escape on `--allow-dir`**: added `has_symlink_component()` using `std.sys.Fs.lstat()` on the target path and parent components to reject symbolic link escapes.
- **Emptied file content returning after restart**: `rag_index_path` now counts emptied previously indexed sources in `files_removed` so the removal is persisted to disk.
- **`chunk_size` / `overlap` ignored on unchanged files**: stored `chunk_size` and `overlap` on `SourceSummary`, bumped `INDEX_VERSION` to `4`, and included both in `RagStore.is_unchanged()`.
- **Security hardening**: passed `-q` (first arg) and `--noproxy '*'` to `curl` so `~/.curlrc` and proxy env vars cannot weaken IP pinning; applied `is_supported_file()` filtering to single-file `rag_index_path` calls (blocks `.pem`, `.key`, `.env`, etc.).

## v1.0.0 (Stable)

### Added
- Per-source result diversity (`max_per_source`, default `1`, `0` = unlimited) in `RagStore.search()` and `rag_search`, lifting the 35-question repo eval to **85.7% Top-1 / 100.0% Top-5** and the 20-question unseen `pkg/mcp` eval to **70.0% Top-5**.
- Stale-lock recovery (30 s TTL) in `acquire_lock()`.
- POSIX benchmark script (`scripts/bench.sh`).
- 20-question unseen codebase eval (`eval/questions_unseen.json`, `scripts/eval_unseen.ps1`).

### Security & Reliability
- Resolve hostnames via `std.sys.Dns.resolve()`, reject any hostname returning a private/loopback/link-local/IPv6 address (blocking DNS-based SSRF such as `127.0.0.1.nip.io`), and pin the validated public IPv4 via `curl --resolve <host>:<port>:<ip>` on every redirect hop to prevent DNS rebinding.
- Add `url_port()` helper for explicit and default ports (`80` / `443`) with test coverage.
- Upgrade `RagStore.save()` to use an exclusive `O_CREAT | O_EXCL` lockfile (`std.sys.OpenHow.CreateNew`) with retry/backoff and `defer` cleanup.

## v0.3.0 (pre-release)

### Fixed
- Separate tokens on Unicode punctuation and spaces (em-dash `—`, curly quotes `“”`/`‘’`, NBSP, Bengali `।`/`॥`, CJK and fullwidth punctuation) instead of sticking them to words.
- Bump `INDEX_VERSION` to `3` and clear cached `(file_size, file_mtime_ns)` stamps when loading an older index version so the next `rag_index_path` re-indexes files automatically with the updated tokenizer.
- Block all IPv6 literals, shorthand/integer/hex/octal IPv4 bypasses, `%` in hostnames, and embedded userinfo in web fetch URLs (including after redirects).
- Prevent partial scans (`max_files`) or unreadable folders from pruning valid files from the index by verifying `std.sys.Fs.exists()` before removing.
- Fix HTML `<script>`/`<style>`/`<noscript>`/`<template>` parsing when bodies contain `<` (e.g. `i<n`).
- Resolve relative HTML links (`api.html`, `./sub/page.html`, `../page.html`) against the base URL directory.
- Pass `--globoff` to `curl`.

### Added
- camelCase and snake_case identifier splitting (keeping full symbol tokens too).
- Hard chunk length cap on oversized single lines, splitting safely on UTF-8 char boundaries.
- Incremental BM25 `doc_freq` / `total_tokens` updates, skip unchanged files, and delete-pruning in `rag_index_path`.
- `--allow-dir DIR` / `BLOOD_RAG_ALLOW_DIRS` path restriction and `..` traversal rejection.
- `--print-config <client>`, `--help`, and `--version` CLI flags.
- Reproducible benchmark script (`scripts/bench.ps1`) and 35-question eval set (`eval/questions.json`, `eval/RESULTS.md`, `scripts/eval.ps1`).
- Linux & Windows CI workflow (`.github/workflows/ci.yml`) and release artifact workflow (`.github/workflows/release.yml`).

### Benchmarks & Eval
- 100 / 1,000 / 10,000-file benchmark published in `README.md`.
- 35-question eval improved from **65.7% Top-1 / 91.4% Top-5** to **82.9% Top-1 / 97.1% Top-5**.

## v0.2.0
- Initial MCP stdio server in Blood with BM25 local RAG, HTML-to-text web extraction, and persistent local task tracker (13 tools).
