#!/usr/bin/env python3
"""Cross-platform MCP search quality evaluation runner for blood_rag."""
import argparse
import json
import os
import subprocess
import sys
import tempfile


def rpc(req_id, method, params=None):
    msg = {"jsonrpc": "2.0", "id": req_id, "method": method}
    if params is not None:
        msg["params"] = params
    return json.dumps(msg)


def run_eval(
    exe: str,
    targets: list[str],
    questions_path: str,
    min_top1: int = 0,
    min_top5: int = 0,
) -> int:
    with open(questions_path, "r", encoding="utf-8") as f:
        questions = json.load(f)

    with tempfile.TemporaryDirectory(prefix="blood_rag_eval_") as tmp:
        idx = os.path.join(tmp, "index.json")
        msgs = [
            rpc(1, "initialize", {
                "protocolVersion": "2025-11-25",
                "capabilities": {},
                "clientInfo": {"name": "eval.py", "version": "1.0.5"},
            }),
            json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}),
        ]
        rid = 2
        for t in targets:
            msgs.append(rpc(rid, "tools/call", {
                "name": "rag_index_path",
                "arguments": {"path": t.replace("\\", "/"), "max_files": 5000},
            }))
            rid += 1
        for item in questions:
            msgs.append(rpc(rid, "tools/call", {
                "name": "rag_search",
                "arguments": {"query": item["q"], "top_k": 5},
            }))
            rid += 1

        proc = subprocess.run(
            [exe, "--index", idx],
            input="\n".join(msgs) + "\n",
            text=True,
            capture_output=True,
            encoding="utf-8",
            check=True,
        )
        lines = [ln for ln in proc.stdout.splitlines() if ln.strip()]
        # Skip initialize response (id=1) and index responses (len(targets)).
        search_lines = lines[1 + len(targets):]

        top1 = 0
        top5 = 0
        misses = []
        for item, raw in zip(questions, search_lines):
            expected = item["expected"].replace("\\", "/")
            resp = json.loads(raw)
            payload = json.loads(resp["result"]["content"][0]["text"])
            sources = [h["source"].replace("\\", "/") for h in payload.get("hits", [])]
            if sources and sources[0].endswith(expected):
                top1 += 1
            if any(s.endswith(expected) for s in sources):
                top5 += 1
            else:
                misses.append((item["q"], expected, sources))

        total = len(questions)
        print(f"Evaluated {total} questions ({questions_path}):")
        print(f"  Top-1: {top1} / {total} ({100.0 * top1 / total:.1f}%)")
        print(f"  Top-5: {top5} / {total} ({100.0 * top5 / total:.1f}%)")
        if misses:
            print("Misses:")
            for q, exp, got in misses:
                print(f"  - {q} -> expected {exp}, got {', '.join(got)}")
        failed = False
        if top1 < min_top1:
            print(f"FAIL: Top-1 {top1} < minimum {min_top1}", file=sys.stderr)
            failed = True
        if top5 < min_top5:
            print(f"FAIL: Top-5 {top5} < minimum {min_top5}", file=sys.stderr)
            failed = True
        return 1 if failed else 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--exe", default="./blood_rag")
    parser.add_argument("--questions", default="eval/questions.json")
    parser.add_argument("--target", action="append", default=[])
    parser.add_argument("--min-top1", type=int, default=0)
    parser.add_argument("--min-top5", type=int, default=0)
    args = parser.parse_args()
    targets = args.target or [
        os.path.abspath("src"),
        os.path.abspath("README.md"),
        os.path.abspath("package.blood"),
    ]
    return run_eval(args.exe, targets, args.questions, args.min_top1, args.min_top5)


if __name__ == "__main__":
    sys.exit(main())
