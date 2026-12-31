#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LABEL="${1:-gpu-default}"
BIN="${REPO_ROOT}/build/gpu/gpu_bench"
GIT_SHA="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"

if [[ ! -x "${BIN}" ]]; then
  echo "GPU benchmark binary not found at ${BIN}. Run scripts/build_gpu_bench.sh first." >&2
  exit 1
fi

if [[ -d /usr/lib/wsl/lib ]]; then
  export LD_LIBRARY_PATH="/usr/lib/wsl/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
fi

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${REPO_ROOT}/runs/gpu-${STAMP}-${LABEL}"
mkdir -p "${RUN_DIR}"

POWER_LOG="${RUN_DIR}/power.csv"
RAW_JSON="${RUN_DIR}/raw.json"
MERGED_JSON="${RUN_DIR}/merged.json"

POWER_LIMIT_W="$(nvidia-smi -q -d POWER | awk '/Current Power Limit/ && !found {print $5; found=1}')"

nvidia-smi --query-gpu=power.draw --format=csv,noheader,nounits -lms 100 > "${POWER_LOG}" &
SMI_PID=$!
trap 'kill "${SMI_PID}" 2>/dev/null || true' EXIT

"${BIN}" > "${RAW_JSON}"
kill "${SMI_PID}" 2>/dev/null || true
wait "${SMI_PID}" 2>/dev/null || true
trap - EXIT

python3 - "${RAW_JSON}" "${POWER_LOG}" "${POWER_LIMIT_W}" "${MERGED_JSON}" <<'EOF'
import json
import sys
from pathlib import Path

raw = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
samples = []
for line in Path(sys.argv[2]).read_text(encoding="utf-8").splitlines():
    line = line.strip()
    try:
        val = float(line)
        if val > 0:
            samples.append(val)
    except ValueError:
        pass

if samples:
    # Drop first/last idle edge samples if we have enough samples
    core = samples[2:-2] if len(samples) > 8 else samples
    raw["avg_power_w"] = round(sum(core) / len(core), 2)
try:
    raw["power_limit_w"] = round(float(sys.argv[3]), 2)
except ValueError:
    raw["power_limit_w"] = None

Path(sys.argv[4]).write_text(json.dumps(raw, indent=2) + "\n", encoding="utf-8")
EOF

PYTHONPATH="${REPO_ROOT}" python3 -m src.hpl_hpcg.parser \
  --benchmark gpu \
  --input "${MERGED_JSON}" \
  --log "${REPO_ROOT}/results/runs.jsonl" \
  --label "${LABEL}" \
  --git-sha="${GIT_SHA}" \
  --blas="cublas"
