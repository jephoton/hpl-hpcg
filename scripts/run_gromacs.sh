#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LABEL="${1:-gmx-default}"
GMX_EXTRA_ARGS="${2:--nb gpu -pme gpu -ntmpi 1 -ntomp 8 -pin on}"
GMX_NSTEPS="${GMX_NSTEPS:-15000}"
GMX_BIN="${GMX_BIN:-${HOME}/.local/gromacs-2024.4/bin/gmx}"
GIT_SHA="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"

if [[ ! -x "${GMX_BIN}" ]]; then
  echo "GROMACS binary not found at ${GMX_BIN}. Run scripts/build_gromacs.sh first." >&2
  exit 1
fi

if [[ -d /usr/lib/wsl/lib ]]; then
  export LD_LIBRARY_PATH="/usr/lib/wsl/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
fi

BENCH_DIR="${REPO_ROOT}/runs/gromacs-water-tpr"
TPR_FILE="${BENCH_DIR}/water.tpr"
mkdir -p "${BENCH_DIR}"

if [[ ! -f "${TPR_FILE}" ]]; then
  # Generate a reproducible ~50k-atom SPC/E water box benchmark using built-in oplsaa.ff
  "${GMX_BIN}" solvate -cs spc216.gro -box 8 8 8 -o "${BENCH_DIR}/raw.gro" >/dev/null 2>&1
  NWATER="$(grep -c "OW" "${BENCH_DIR}/raw.gro")"

  cat > "${BENCH_DIR}/topol.top" <<EOF
#include "oplsaa.ff/forcefield.itp"
#include "oplsaa.ff/spce.itp"

[ system ]
SPC/E Water Box Benchmark

[ molecules ]
SOL ${NWATER}
EOF

  # Quick steepest-descent energy minimization to relax box-seam contacts
  cat > "${BENCH_DIR}/em.mdp" <<'EOF'
integrator               = steep
nsteps                   = 200
emtol                    = 1000.0
cutoff-scheme            = Verlet
coulombtype              = PME
rcoulomb                 = 1.0
rvdw                     = 1.0
EOF

  "${GMX_BIN}" grompp \
    -f "${BENCH_DIR}/em.mdp" \
    -c "${BENCH_DIR}/raw.gro" \
    -p "${BENCH_DIR}/topol.top" \
    -o "${BENCH_DIR}/em.tpr" >/dev/null 2>&1
  (
    cd "${BENCH_DIR}"
    "${GMX_BIN}" mdrun -s em.tpr -deffnm em -ntmpi 1 -ntomp 8 >/dev/null 2>&1
  )

  cat > "${BENCH_DIR}/md.mdp" <<'EOF'
integrator               = md
dt                       = 0.002
nsteps                   = 5000
nstxout                  = 0
nstvout                  = 0
nstenergy                = 0
nstlog                   = 5000
cutoff-scheme            = Verlet
coulombtype              = PME
rcoulomb                 = 1.0
rvdw                     = 1.0
tcoupl                   = V-rescale
tc-grps                  = System
tau_t                    = 0.5
ref_t                    = 300
pcoupl                   = no
constraints              = h-bonds
EOF

  "${GMX_BIN}" grompp \
    -f "${BENCH_DIR}/md.mdp" \
    -c "${BENCH_DIR}/em.gro" \
    -p "${BENCH_DIR}/topol.top" \
    -o "${TPR_FILE}" >/dev/null 2>&1
fi

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
RUN_DIR="${REPO_ROOT}/runs/gmx-${STAMP}-${LABEL}"
mkdir -p "${RUN_DIR}"

(
  cd "${RUN_DIR}"
  # shellcheck disable=SC2086
  "${GMX_BIN}" mdrun -s "${TPR_FILE}" -deffnm md -noconfout -nsteps "${GMX_NSTEPS}" -resethway ${GMX_EXTRA_ARGS} 2>&1 | tee mdrun.out
)

PYTHONPATH="${REPO_ROOT}" python3 -m src.hpl_hpcg.parser \
  --benchmark gromacs \
  --input "${RUN_DIR}/md.log" \
  --log "${REPO_ROOT}/results/runs.jsonl" \
  --label "${LABEL}" \
  --git-sha="${GIT_SHA}" \
  --binding="${GMX_EXTRA_ARGS}"
