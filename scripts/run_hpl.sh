#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-${REPO_ROOT}/configs/HPL.dat}"
LABEL="${2:-baseline}"
MPI_RANKS="${MPI_RANKS:-4}"
OMP_THREADS="${OMP_THREADS:-4}"

BIN="${REPO_ROOT}/build/hpl/xhpl"
if [[ ! -x "${BIN}" ]]; then
  echo "HPL binary not found at ${BIN}. Run scripts/build_hpl.sh first." >&2
  exit 1
fi

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${REPO_ROOT}/runs/hpl-${STAMP}-${LABEL}"
mkdir -p "${RUN_DIR}"
cp "${CONFIG}" "${RUN_DIR}/HPL.dat"

OUT_FILE="${RUN_DIR}/hpl.out"
(
  cd "${RUN_DIR}"
  OMP_NUM_THREADS="${OMP_THREADS}" \
  OPENBLAS_NUM_THREADS="${OMP_THREADS}" \
  mpirun --use-hwthread-cpus -np "${MPI_RANKS}" "${BIN}" | tee "${OUT_FILE}"
)

PYTHONPATH="${REPO_ROOT}" python3 -m src.hpl_hpcg.parser \
  --benchmark hpl \
  --input "${OUT_FILE}" \
  --log "${REPO_ROOT}/results/runs.jsonl" \
  --label "${LABEL}" \
  --mpi-ranks "${MPI_RANKS}" \
  --omp-threads "${OMP_THREADS}"
