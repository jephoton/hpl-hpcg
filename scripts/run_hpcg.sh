#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-${REPO_ROOT}/configs/hpcg.dat}"
LABEL="${2:-baseline}"
MPI_RANKS="${MPI_RANKS:-4}"
OMP_THREADS="${OMP_THREADS:-4}"

BIN="${REPO_ROOT}/build/hpcg/xhpcg"
if [[ ! -x "${BIN}" ]]; then
  echo "HPCG binary not found at ${BIN}. Run scripts/build_hpcg.sh first." >&2
  exit 1
fi

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${REPO_ROOT}/runs/hpcg-${STAMP}-${LABEL}"
mkdir -p "${RUN_DIR}"
cp "${CONFIG}" "${RUN_DIR}/hpcg.dat"

(
  cd "${RUN_DIR}"
  OMP_NUM_THREADS="${OMP_THREADS}" \
  OMP_PROC_BIND=close \
  OMP_PLACES=cores \
  mpirun --use-hwthread-cpus -np "${MPI_RANKS}" "${BIN}"
)

RESULT_TXT="$(ls -t "${RUN_DIR}"/HPCG-Benchmark_*.txt | head -n 1)"
PYTHONPATH="${REPO_ROOT}" python3 -m src.hpl_hpcg.parser \
  --benchmark hpcg \
  --input "${RESULT_TXT}" \
  --log "${REPO_ROOT}/results/runs.jsonl" \
  --label "${LABEL}" \
  --mpi-ranks "${MPI_RANKS}" \
  --omp-threads "${OMP_THREADS}"
