# Architecture

## Goal and system boundary

This repository is a local, single-node HPC benchmarking lab running inside Linux (WSL2 Ubuntu, 16c/32t x86_64 AVX2+FMA, 62 GiB RAM, 16 GiB NVIDIA GPU). It covers building benchmarks from source, running controlled experiments across CPU, GPU, and storage with explicit placement/power telemetry, checking verification, and recording provenance-tagged metrics in `results/runs.jsonl`.

Out of scope for the local lab: physical multi-node cluster networking (InfiniBand / multi-node UCX fabric). Multi-node scaling is covered as a synthesis readthrough in M3 unless remote cluster access is added later.

## Implemented components (as of end of M1)

```mermaid
flowchart LR
    cfg["configs/HPL.dat & hpcg.dat\n(M0-2)"] --> cpu["scripts/run_hpl.sh & run_hpcg.sh\nMPI/OMP pinning + provenance\n(M0-2, M0-3)"]
    build["scripts/build_hpl.sh & build_hpcg.sh\n(M0-2)"] --> cpu
    gpu_src["src/gpu_bench/gpu_bench.cu\nCUDA/cuBLAS + VRAM Triad\n(M1-6)"] --> gpu["scripts/run_gpu_bench.sh\n100ms nvidia-smi power sampler\n(M1-6)"]
    fio["scripts/run_fio.sh\next4 direct=1 4-pattern I/O\n(M1-7)"] --> raw["runs/ raw logs\n(gitignored)"]
    cpu --> raw
    gpu --> raw
    raw --> parser["src/hpl_hpcg/parser.py\nHPL + HPCG + GPU + FIO\n(M0-2, M0-3, M1-6, M1-7)"]
    parser -->|"VALID / PASSED"| log["results/runs.jsonl\n(M0-2..M1-7)"]
    parser -->|"INVALID / FAILED"| fail["Non-zero exit\n(unlogged)"]
    tests["tests/test_parser.py\n12 unit tests\n(M0-2..M1-7)"] -.-> parser
```

## Verified commands

- Unit tests: `python -m unittest discover -s tests -v` (12/12 passing on Windows & WSL2)
- Build CPU HPL & HPCG (WSL2): `bash scripts/build_hpl.sh` and `bash scripts/build_hpcg.sh`
- Build & run native GPU benchmark (WSL2): `bash scripts/build_gpu_bench.sh && bash scripts/run_gpu_bench.sh <label>`
- Run 4-pattern FIO storage benchmark (WSL2): `bash scripts/run_fio.sh`
- Analysis notes: [docs/m0-cpu-bottlenecks.md](m0-cpu-bottlenecks.md), [docs/m1-gpu-power-cap.md](m1-gpu-power-cap.md), [docs/m1-storage-fio.md](m1-storage-fio.md)
