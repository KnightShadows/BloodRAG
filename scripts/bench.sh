#!/usr/bin/env bash
set -euo pipefail

EXE="${1:-./blood_rag}"
SIZES=(100 1000 10000)
ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT

echo "Build: blood build blood_rag.main -o blood_rag --offline"
echo "Machine: $(uname -srm) | CPUs: $(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo '?')"
echo "File template: ~150 bytes synthetic Markdown (1 chunk per file)"
echo ""

for N in "${SIZES[@]}"; do
  DIR="$ROOT/n$N"
  IDX="$ROOT/idx_$N.json"
  mkdir -p "$DIR"
  for i in $(seq 1 "$N"); do
    printf '# Document %d\nBenchmark file %d covering Blood algebraic effects, BM25 ranking, incremental updates, and MCP stdio servers.\nUnique key: key_%d.\n' "$i" "$i" "$i" > "$DIR/doc_$i.md"
  done

  M_INDEX="$(printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"bench","version":"0.3.0"}}}\n{"jsonrpc":"2.0","method":"notifications/initialized"}\n{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rag_index_path","arguments":{"path":"%s","max_files":%d}}}\n' "$DIR" "$N")"
  MID=$((N / 2))
  M_SEARCH="$(printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"bench","version":"0.3.0"}}}\n{"jsonrpc":"2.0","method":"notifications/initialized"}\n{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rag_search","arguments":{"query":"algebraic effects key_%d","top_k":5}}}\n' "$MID")"

  T0=$(date +%s%3N); printf '%s\n' "$M_INDEX" | "$EXE" --index "$IDX" >/dev/null; T1=$(date +%s%3N)
  T2=$(date +%s%3N); printf '%s\n' "$M_INDEX" | "$EXE" --index "$IDX" >/dev/null; T3=$(date +%s%3N)
  T4=$(date +%s%3N); printf '%s\n' "$M_SEARCH" | "$EXE" --index "$IDX" >/dev/null; T5=$(date +%s%3N)
  BYTES=$(wc -c < "$IDX")
  MB=$(awk -v b="$BYTES" 'BEGIN { printf "%.2f", b / 1048576 }')
  echo "N=$N | cold=$((T1 - T0))ms | unchanged=$((T3 - T2))ms | load+search=$((T5 - T4))ms | index=${MB}MB"
  rm -rf "$DIR" "$IDX" "$IDX.lock" "$IDX.tasks.json"
done
