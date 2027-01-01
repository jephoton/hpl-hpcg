#!/usr/bin/env bash
#SBATCH --job-name=hpl-lab
#SBATCH --partition=local
#SBATCH --nodes=1
#SBATCH --ntasks=4
#SBATCH --cpus-per-task=4
#SBATCH --time=00:05:00
#SBATCH --output=runs/slurm-hpl-%j.out

set -euo pipefail

echo "Slurm job ${SLURM_JOB_ID} (ntasks=${SLURM_NTASKS}, cpus-per-task=${SLURM_CPUS_PER_TASK})"
MPI_RANKS="${SLURM_NTASKS}" OMP_THREADS="${SLURM_CPUS_PER_TASK}" \
MPI_BIND_FLAGS="--map-by ppr:${SLURM_NTASKS}:node:PE=${SLURM_CPUS_PER_TASK} --bind-to core" \
bash scripts/run_hpl.sh configs/HPL.dat "slurm-hpl-job${SLURM_JOB_ID}"
