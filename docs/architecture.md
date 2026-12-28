# Architecture (Provisional — M0)

## Goal and system boundary

This repository is a local, single-node HPC benchmarking lab running inside Linux (WSL2 Ubuntu). It covers building benchmarks from source, running controlled experiments, checking numerical verification (such as HPL/HPCG residual checks), and recording structured run metadata so tuning changes can be compared cleanly.

Out of scope for the local lab: physical multi-node cluster networking (InfiniBand / multi-node UCX fabric). Multi-node scaling is covered as a synthesis readthrough in M3 unless remote cluster access is added later.

## First-slice flow (M0)

The M0 architecture settles one key design question: **how benchmark builds, run parameters, verification, and result logging stay separated so any tuning experiment is reproducible and comparable**.

```mermaid
flowchart LR
    cfg["Run Config\n(HPL.dat / hpcg.dat / env)"] --> runner["Benchmark Runner\n(WSL2 Ubuntu)"]
    bin["Built Binary\n(vendor/build, gitignored)"] --> runner
    runner --> raw["Raw Output\n(runs/, gitignored)"]
    raw --> parser["Result Parser &\nVerifier"]
    parser -->|"Residual PASS + metrics"| log["Structured Run Log\n(results/runs.jsonl)"]
    parser -->|"Residual FAIL / error"| fail["Flag Invalid Run"]
```

## Planned components

- `scripts/` — build helpers and benchmark runners invoked inside WSL2 Ubuntu.
- `configs/` — version-controlled benchmark parameter files (`HPL.dat`, `hpcg.dat`, env presets).
- `results/` — compact, committed JSONL/CSV summaries of verified runs (no raw logs or host-identifying paths).
- `docs/decisions/` — ADRs for consequential toolchain or methodology choices.

Revisit this document after M0 once the WSL2 capability spike and first baseline runs land.
