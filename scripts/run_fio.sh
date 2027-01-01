#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_BASE="${1:-${HOME}/.cache}"
LABEL_PREFIX="${2:-ext4}"
SIZE="${FIO_SIZE:-512M}"
RUNTIME="${FIO_RUNTIME:-8}"
DIRECT_IO="${FIO_DIRECT:-1}"
GIT_SHA="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
WORK_DIR="${TARGET_BASE}/hpl-hpcg-fio-${STAMP}-$$"
RUN_DIR="${REPO_ROOT}/runs/fio-${STAMP}-${LABEL_PREFIX}"
mkdir -p "${WORK_DIR}" "${RUN_DIR}"
trap 'rm -rf "${WORK_DIR}"' EXIT

run_job() {
  local name="$1" rw="$2" bs="$3" iodepth="$4"
  local out_json="${RUN_DIR}/${name}.json"

  fio \
    --name="${name}" \
    --directory="${WORK_DIR}" \
    --filename="fio_test.dat" \
    --rw="${rw}" \
    --bs="${bs}" \
    --size="${SIZE}" \
    --numjobs=1 \
    --ioengine=libaio \
    --iodepth="${iodepth}" \
    --direct="${DIRECT_IO}" \
    --time_based \
    --runtime="${RUNTIME}" \
    --group_reporting \
    --output-format=json \
    --output="${out_json}"

  PYTHONPATH="${REPO_ROOT}" python3 -m src.hpl_hpcg.parser \
    --benchmark fio \
    --input "${out_json}" \
    --log "${REPO_ROOT}/results/runs.jsonl" \
    --label "fio-${LABEL_PREFIX}-${name}" \
    --git-sha="${GIT_SHA}" \
    --binding="bs=${bs},qd=${iodepth},direct=${DIRECT_IO},fs=${LABEL_PREFIX}"
}

run_job "seq_write_1m"  "write"     "1M"  16
run_job "seq_read_1m"   "read"      "1M"  16
run_job "rand_read_4k"  "randread"  "4k"  32
run_job "rand_write_4k" "randwrite" "4k"  32
