#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BENCH_DIR="${BENCH_DIR:-$HOME/openhands-benchmarks}"

echo "== Host checks =="
if ! command -v docker >/dev/null 2>&1; then
  echo "docker CLI is missing inside WSL. Install Docker Desktop and enable Ubuntu integration." >&2
  exit 1
fi
docker info >/dev/null

echo "== Ubuntu packages =="
sudo apt-get update
sudo apt-get install -y git curl ca-certificates make build-essential python3 python3-venv

echo "== uv =="
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi
uv --version

echo "== OpenHands benchmarks =="
if [ -d "$BENCH_DIR/.git" ]; then
  git -C "$BENCH_DIR" pull --ff-only
else
  git clone --depth 1 --recurse-submodules --shallow-submodules https://github.com/OpenHands/benchmarks.git "$BENCH_DIR"
fi
git -C "$BENCH_DIR" submodule update --init --recursive --depth 1
git -C "$BENCH_DIR" rev-parse HEAD | tee "$BENCH_DIR/OPENHANDS_BENCHMARKS_REVISION.txt"

mkdir -p "$BENCH_DIR/.llm_config" "$BENCH_DIR/runs"
cp "$REPO_ROOT/smoke_instances.txt" "$BENCH_DIR/smoke_instances.txt"

echo "== Local llama.cpp base URL =="
LLAMA_BASE_URL="${LLAMA_BASE_URL:-}"
if [ -z "$LLAMA_BASE_URL" ]; then
  candidates=(
    "http://host.docker.internal:8080/v1"
    "http://$(awk '/^nameserver / { print $2; exit }' /etc/resolv.conf):8080/v1"
    "http://127.0.0.1:8080/v1"
  )
  for candidate in "${candidates[@]}"; do
    if curl -fsS -H "Authorization: Bearer local-llm" "$candidate/models" >/dev/null 2>&1; then
      LLAMA_BASE_URL="$candidate"
      break
    fi
  done
fi

if [ -z "$LLAMA_BASE_URL" ]; then
  echo "Could not reach llama-server from WSL. Set LLAMA_BASE_URL manually and rerun." >&2
  exit 1
fi
echo "Using LLAMA_BASE_URL=$LLAMA_BASE_URL"

python3 - "$LLAMA_BASE_URL" "$BENCH_DIR/.llm_config/qwen36_iq3_llamacpp.json" <<'PY'
import json
import sys
base_url, out_path = sys.argv[1:3]
config = {
    "model": "openai/qwen3.6-27b-iq3xxs",
    "base_url": base_url,
    "api_key": "local-llm",
    "temperature": 0.2,
    "top_p": 0.95,
    "max_tokens": 16384,
}
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(config, f, indent=2)
    f.write("\n")
PY

echo "== Python environment =="
cd "$BENCH_DIR"
uv sync
uv run validate-cfg .llm_config/qwen36_iq3_llamacpp.json

echo "OpenHands benchmarks are ready at $BENCH_DIR"
