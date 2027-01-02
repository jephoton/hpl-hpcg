# Architecture

## Goal and system boundary

This repository is a local, single-node HPC-AI benchmarking lab running inside Linux (WSL2 Ubuntu, 16c/32t x86_64 AVX2+FMA, 62 GiB RAM, 16 GiB NVIDIA GPU, NVMe). It covers building benchmarks and scientific apps from source, submitting jobs through Slurm, running controlled experiments across CPU, GPU, and storage with explicit placement/power telemetry, verifying outputs, and recording provenance-tagged metrics in `results/runs.jsonl`.

Out of scope for local execution: physical multi-node cluster networking (InfiniBand / UCX / GPUDirect RDMA / Lustre), covered in the M3 synthesis readthrough ([docs/m3-synthesis.md](m3-synthesis.md)).

## Implemented components (complete — M0 through M3)

```mermaid
flowchart LR
    slurm["Cluster Scheduler: Slurm 25.11\nscripts/setup_slurm_local.sh\nscripts/slurm/*.sbatch (M3-14)"] --> cpu["CPU: HPL & HPCG\nscripts/run_hpl.sh, run_hpcg.sh\n(M0-2, M0-3)"]
    slurm --> gmx["Sci App: GROMACS 2024.4 CUDA\nscripts/build_gromacs.sh, run_gromacs.sh\n(M2-10)"]
    gpu["GPU: CUDA/cuBLAS + DVFS\nsrc/gpu_bench/gpu_bench.cu\nscripts/run_gpu_bench.sh (M1-6)"] --> raw["runs/ raw logs\n(gitignored)"]
    fio["Storage: FIO 4-pattern ext4\nscripts/run_fio.sh (M1-7)"] --> raw
    cpu --> raw
    gmx --> raw
    raw --> parser["src/hpl_hpcg/parser.py\nHPL + HPCG + GPU + FIO + GROMACS\n(M0-2..M2-10)"]
    parser -->|"VALID / PASSED"| log["results/runs.jsonl\n22 verified runs (M0-2..M3-14)"]
    parser -->|"INVALID / FAILED"| fail["Non-zero exit\n(unlogged)"]
    tests["tests/test_parser.py\n14 unit tests\n(M0-2..M2-10)"] -.-> parser
    ai["AI Bridge & Multi-Node Synthesis\ndocs/m2-ai-scc-bridge.md (M2-11)\ndocs/m3-synthesis.md (M3-15)"] -.-> log
```

## Verified commands

- Unit tests: `python -m unittest discover -s tests -v` (14/14 passing)
- CPU HPL & HPCG (WSL2): `bash scripts/build_hpl.sh`, `bash scripts/build_hpcg.sh`, `bash scripts/run_hpl.sh`, `bash scripts/run_hpcg.sh`
- Native GPU benchmark (WSL2): `bash scripts/build_gpu_bench.sh && bash scripts/run_gpu_bench.sh <label>`
- FIO storage benchmark (WSL2): `bash scripts/run_fio.sh`
- GROMACS 2024.4 CUDA MD (WSL2): `bash scripts/build_gromacs.sh && bash scripts/run_gromacs.sh <label> "<flags>"`
- Single-node Slurm (WSL2): `sudo bash scripts/setup_slurm_local.sh && sbatch --wait scripts/slurm/hpl.sbatch`
- Analysis & synthesis docs: [m0-cpu-bottlenecks.md](m0-cpu-bottlenecks.md) · [m1-gpu-power-cap.md](m1-gpu-power-cap.md) · [m1-storage-fio.md](m1-storage-fio.md) · [m2-gromacs.md](m2-gromacs.md) · [m2-ai-scc-bridge.md](m2-ai-scc-bridge.md) · [m3-slurm.md](m3-slurm.md) · [m3-synthesis.md](m3-synthesis.md)
