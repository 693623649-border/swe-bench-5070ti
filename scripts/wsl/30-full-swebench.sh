#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BENCH_DIR="${BENCH_DIR:-$HOME/openhands-benchmarks}"
CONFIG="${CONFIG:-$BENCH_DIR/.llm_config/qwen36_iq3_llamacpp.json}"
OUT_ROOT="${OUT_ROOT:-$BENCH_DIR/runs/qwen36_iq3_verified_pass1}"
RUN_ID="${RUN_ID:-qwen36_iq3_verified_pass1}"
MAX_WORKERS_IMAGES="${MAX_WORKERS_IMAGES:-2}"

cd "$BENCH_DIR"
mkdir -p "$OUT_ROOT"

echo "== Local model reachability from Docker =="
docker run --rm curlimages/curl:latest -fsS \
  -H "Authorization: Bearer local-llm" \
  http://host.docker.internal:8080/v1/models
echo

echo "== Validate LLM config =="
uv run validate-cfg "$CONFIG"

echo "== Build all SWE-bench Verified images =="
uv run python -m benchmarks.swebench.build_images \
  --dataset princeton-nlp/SWE-bench_Verified \
  --split test \
  --image ghcr.io/openhands/eval-agent-server \
  --target source-minimal \
  --max-workers "$MAX_WORKERS_IMAGES"

echo "== Run full OpenHands SWE-bench Verified inference =="
uv run swebench-infer "$CONFIG" \
  --dataset princeton-nlp/SWE-bench_Verified \
  --split test \
  --workspace docker \
  --num-workers 1 \
  --max-iterations 100 \
  --n-critic-runs 1 \
  --output-dir "$OUT_ROOT" | tee "$OUT_ROOT/infer.log"

OUTPUT_JSON="$(find "$OUT_ROOT" -name output.jsonl -printf '%T@ %p\n' | sort -nr | head -n1 | cut -d' ' -f2-)"
if [ -z "$OUTPUT_JSON" ]; then
  echo "Could not find output.jsonl under $OUT_ROOT" >&2
  exit 1
fi

echo "== Evaluate full predictions =="
uv run swebench-eval "$OUTPUT_JSON" \
  --dataset princeton-nlp/SWE-bench_Verified \
  --split test \
  --run-id "$RUN_ID" \
  --workers 1 \
  --no-modal \
  --timeout 1800 \
  --output-file "${OUTPUT_JSON%.jsonl}.swebench.jsonl" | tee "$OUT_ROOT/eval.log"

bash "$REPO_ROOT/scripts/wsl/40-summarize-run.sh" "$OUT_ROOT" || true

echo "Full output: $OUTPUT_JSON"
