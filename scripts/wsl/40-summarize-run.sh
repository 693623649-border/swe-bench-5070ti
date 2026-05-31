#!/usr/bin/env bash
set -euo pipefail

RUN_DIR="${1:-}"
if [ -z "$RUN_DIR" ]; then
  echo "Usage: bash scripts/wsl/40-summarize-run.sh <run-dir>" >&2
  exit 2
fi

OUTPUT_JSON="$(find "$RUN_DIR" -name output.jsonl -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -n1 | cut -d' ' -f2- || true)"
REPORT_JSON="$(find "$RUN_DIR" -name '*.report.json' -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -n1 | cut -d' ' -f2- || true)"

python3 - "$OUTPUT_JSON" "$REPORT_JSON" <<'PY'
import json
import sys
from pathlib import Path

output_path = Path(sys.argv[1]) if sys.argv[1] else None
report_path = Path(sys.argv[2]) if sys.argv[2] else None

print("== Run summary ==")
if not output_path or not output_path.exists():
    print("OpenHands output: not found")
else:
    rows = []
    with output_path.open("r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                rows.append(json.loads(line))
    empty_patches = 0
    errors = 0
    for row in rows:
        if row.get("error"):
            errors += 1
        result = row.get("test_result") or {}
        patch = result.get("git_patch") or result.get("model_patch") or ""
        if not patch.strip():
            empty_patches += 1
    print(f"OpenHands output: {output_path}")
    print(f"instances_completed={len(rows)} empty_patches={empty_patches} errors={errors}")

if not report_path or not report_path.exists():
    print("SWE-bench report: not found")
else:
    report = json.loads(report_path.read_text(encoding="utf-8"))
    resolved = report.get("resolved") or report.get("resolved_ids") or []
    total = report.get("total_instances") or report.get("total") or None
    if isinstance(resolved, int):
        resolved_count = resolved
    else:
        resolved_count = len(resolved)
    denominator = total or "unknown"
    print(f"SWE-bench report: {report_path}")
    print(f"resolved={resolved_count}/{denominator}")
PY

