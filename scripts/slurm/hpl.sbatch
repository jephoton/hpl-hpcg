#!/usr/bin/env bash
#SBATCH --job-name=hpl-lab
#SBATCH --partition=local
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=16
#SBATCH --time=00:05:00
#SBATCH --output=runs/slurm-hpl-%j.out

set -euo pipefail

echo "Slurm job ${SLURM_JOB_ID} on $(hostname -s) (CPUs=${SLURM_CPUS_PER_TASK})"
MPI_RANKS=4 OMP_THREADS=4 \
MPI_BIND_FLAGS="--map-by ppr:4:node:PE=4 --bind-to core" \
bash scripts/run_hpl.sh configs/HPL.dat "slurm-hpl-job${SLURM_JOB_ID}"
