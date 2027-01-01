#!/usr/bin/env bash
#SBATCH --job-name=gmx-lab
#SBATCH --partition=local
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --time=00:05:00
#SBATCH --output=runs/slurm-gmx-%j.out

set -euo pipefail

echo "Slurm job ${SLURM_JOB_ID} on $(hostname -s) (CPUs=${SLURM_CPUS_PER_TASK})"
GMX_NSTEPS=30000 bash scripts/run_gromacs.sh \
  "slurm-gmx-job${SLURM_JOB_ID}" \
  "-nb gpu -pme gpu -update gpu -ntmpi 1 -ntomp 8 -pin on"
