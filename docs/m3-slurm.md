# M3 Cluster Operations: Single-Node Slurm Workflow

Set up a local single-node Slurm `25.11` + Munge instance in WSL2 Ubuntu ([scripts/setup_slurm_local.sh](../scripts/setup_slurm_local.sh)) and submitted verified CPU HPL and GPU-resident GROMACS jobs via `sbatch`.

## Verified `sbatch` runs ([results/runs.jsonl](../results/runs.jsonl))

| Job ID | Script | Resources Requested | Verified Result |
|---:|---|---|---:|
| `2` | [scripts/slurm/hpl.sbatch](../scripts/slurm/hpl.sbatch) | `--nodes=1 --ntasks=4 --cpus-per-task=4` | **`251.09 GFLOP/s`** (`PASSED`, `2.66s`) |
| `3` | [scripts/slurm/gromacs.sbatch](../scripts/slurm/gromacs.sbatch) | `--nodes=1 --ntasks=1 --cpus-per-task=8` | **`435.72 ns/day`** (`5.95s` wall) |

## Real-world Slurm lessons hit locally

1. **`--ntasks` vs `--cpus-per-task` with OpenMPI:** Job 1 initially requested `--ntasks=1 --cpus-per-task=16` and failed with `prte-rmaps-base:alloc-error`, because OpenMPI 5 reads `SLURM_NTASKS=1` from Slurm's environment and refuses to spawn 4 ranks. Switching to `--ntasks=4 --cpus-per-task=4` (MPI ranks = `SLURM_NTASKS`, OpenMP/OpenBLAS threads = `SLURM_CPUS_PER_TASK`) fixed it cleanly.
2. **WSL2 `slurmd` + cgroups:** Without full systemd cgroupv2 delegation in WSL2, `slurmd` requires `CgroupPlugin=disabled` in `/etc/slurm/cgroup.conf` and `/run/munge` + `/run/slurm` created with `munge:munge` / `slurm:slurm` ownership.

## How this generalizes to multi-node SCC / NSCC clusters

On a real multi-node cluster, the exact same `sbatch` script scales up by changing only the `#SBATCH` header:
- `--nodes=4` (span 4 physical servers)
- `--ntasks-per-node=4 --cpus-per-task=16` (hybrid MPI × OpenMP: 4 ranks/node × 16 threads/rank)
- `--gres=gpu:4` (request 4 GPUs per node)
- `--partition=gpu` and `--account=<project>` (target the GPU queue)
- Use `squeue`, `scancel <jobid>`, and `sacct -j <jobid>` to monitor queued, running, and completed jobs.
