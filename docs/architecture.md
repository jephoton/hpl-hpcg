# Architecture

## Goal and system boundary

This repository is a local, single-node HPC benchmarking lab running inside Linux (WSL2 Ubuntu, 16c/32t x86_64 AVX2+FMA, 62 GiB RAM, 16 GiB NVIDIA GPU). It covers building benchmarks and scientific apps from source, running controlled experiments across CPU, GPU, and storage with explicit placement/power telemetry, checking verification, and recording provenance-tagged metrics in `results/runs.jsonl`.

Out of scope for the local lab: physical multi-node cluster networking (InfiniBand / multi-node UCX fabric), covered as a synthesis readthrough in M3.

## Implemented components (as of end of M2)

```mermaid
flowchart LR
    cpu["CPU: HPL & HPCG\nscripts/run_hpl.sh, run_hpcg.sh\n(M0-2, M0-3)"] --> raw["runs/ raw logs\n(gitignored)"]
    gpu["GPU: CUDA/cuBLAS + DVFS\nsrc/gpu_bench/gpu_bench.cu\nscripts/run_gpu_bench.sh (M1-6)"] --> raw
    fio["Storage: FIO 4-pattern ext4\nscripts/run_fio.sh (M1-7)"] --> raw
    gmx["Sci App: GROMACS 2024.4 CUDA\nscripts/build_gromacs.sh, run_gromacs.sh\n(M2-10)"] --> raw
    raw --> parser["src/hpl_hpcg/parser.py\nHPL + HPCG + GPU + FIO + GROMACS\n(M0-2..M2-10)"]
    parser -->|"VALID / PASSED"| log["results/runs.jsonl\n(M0-2..M2-10)"]
    parser -->|"INVALID / FAILED"| fail["Non-zero exit\n(unlogged)"]
    tests["tests/test_parser.py\n14 unit tests\n(M0-2..M2-10)"] -.-> parser
    ai["AI Bridge: InferBench -> SCC\ndocs/m2-ai-scc-bridge.md (M2-11)"] -.-> log
```

## Verified commands

- Unit tests: `python -m unittest discover -s tests -v` (14/14 passing)
- CPU HPL & HPCG (WSL2): `bash scripts/build_hpl.sh`, `bash scripts/build_hpcg.sh`, `bash scripts/run_hpl.sh`, `bash scripts/run_hpcg.sh`
- Native GPU benchmark (WSL2): `bash scripts/build_gpu_bench.sh && bash scripts/run_gpu_bench.sh <label>`
- FIO storage benchmark (WSL2): `bash scripts/run_fio.sh`
- GROMACS 2024.4 CUDA MD (WSL2): `bash scripts/build_gromacs.sh && bash scripts/run_gromacs.sh <label> "<flags>"`
- Analysis notes: [docs/m0-cpu-bottlenecks.md](m0-cpu-bottlenecks.md) · [docs/m1-gpu-power-cap.md](m1-gpu-power-cap.md) · [docs/m1-storage-fio.md](m1-storage-fio.md) · [docs/m2-gromacs.md](m2-gromacs.md) · [docs/m2-ai-scc-bridge.md](m2-ai-scc-bridge.md)
