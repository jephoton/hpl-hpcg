# Architecture

## Goal and system boundary

This repository is a local, single-node HPC benchmarking lab running inside Linux (WSL2 Ubuntu, 16c/32t x86_64 AVX2+FMA, 62 GiB RAM, 16 GiB NVIDIA GPU). It covers building benchmarks from source, running controlled experiments with explicit CPU/GPU placement, checking numerical verification, and recording provenance-tagged run metrics so tuning changes can be compared cleanly.

Out of scope for the local lab: physical multi-node cluster networking (InfiniBand / multi-node UCX fabric). Multi-node scaling is covered as a synthesis readthrough in M3 unless remote cluster access is added later.

## Implemented components (as of end of M0)

```mermaid
flowchart LR
    cfg["configs/HPL.dat & hpcg.dat\n(M0-2)"] --> runner["scripts/run_hpl.sh & run_hpcg.sh\nMPI/OMP binding + provenance\n(M0-2, M0-3)"]
    build["scripts/build_hpl.sh & build_hpcg.sh\n-> build/ binaries (gitignored)\n(M0-2)"] --> runner
    runner --> raw["runs/ raw logs\n(gitignored)\n(M0-2)"]
    raw --> parser["src/hpl_hpcg/parser.py\nverify + git_sha/blas/binding\n(M0-2, M0-3)"]
    parser -->|"PASSED / VALID"| log["results/runs.jsonl\n(M0-2, M0-3)"]
    parser -->|"FAILED / INVALID"| fail["Non-zero exit\n(unlogged)"]
    tests["tests/test_parser.py\n7 unit tests\n(M0-2, M0-3)"] -.-> parser
```

## Verified commands

- Unit tests: `python -m unittest discover -s tests -v` (Windows or WSL2 `python3`)
- Build CPU HPL & HPCG (WSL2 Ubuntu): `bash scripts/build_hpl.sh` and `bash scripts/build_hpcg.sh`
- Run CPU HPL / HPCG (WSL2 Ubuntu): `MPI_RANKS=16 OMP_THREADS=1 MPI_BIND_FLAGS="--map-by core --bind-to core" bash scripts/run_hpl.sh <HPL.dat> <label>`
- M0 Roofline & tuning writeup: [docs/m0-cpu-bottlenecks.md](m0-cpu-bottlenecks.md)
