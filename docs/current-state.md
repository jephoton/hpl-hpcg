# Current state

- **Project type:** solo
- **Scoping level:** `guided`
- **Active milestone:** [M0 — Environment & verified CPU baselines](https://github.com/jephoton/hpl-hpcg/milestone/1)
- **Project board:** [hpl-hpcg board](https://github.com/users/jephoton/projects/4)
- **Active issue:** none in progress; [#3](https://github.com/jephoton/hpl-hpcg/issues/3) (`learning`) is `Ready` ([#1](https://github.com/jephoton/hpl-hpcg/issues/1) and [#2](https://github.com/jephoton/hpl-hpcg/issues/2) done)
- **Active decision records:** none yet (`docs/decisions/`)
- **Architecture:** [docs/architecture.md](docs/architecture.md)

## Relative milestone roadmap

Breadth-first sampler across the core NTU HPC-AI / Student Cluster Competition pillars:

- **M0 — Environment & verified CPU baselines** (~3 issues): WSL2 CPU/GPU/power-cap spike; reproducible CPU HPL and CPU HPCG baselines; initial single-node tuning pass (`HPL.dat`, BLAS, MPI/OpenMP pinning).
- **M1 — GPU compute, power-capping & storage I/O** (~2–3 issues): GPU benchmark under artificial wattage caps (`GFLOP/s` vs `GFLOP/s/W`); storage I/O benchmark with FIO.
- **M2 — Scientific app & AI workload sampler** (~2–3 issues): compile, profile, and tune one real SCC scientific code (e.g. GROMACS or OpenFOAM); connect SCC AI workloads (MLPerf / LLM inference under power cap) to prior InferBench work.
- **M3 — Cluster operations & synthesis** (~2 issues): single-node Slurm / job-script workflow; synthesis readthrough on multi-node scaling (InfiniBand, UCX, collective ops) and decision on next depth areas.

## Next step

Start [#3](https://github.com/jephoton/hpl-hpcg/issues/3) (`learning`): user chooses which CPU HPL and HPCG tuning levers to test first against the verified baselines (`204.31 GFLOP/s` HPL, `5.45 GFLOP/s` HPCG).
