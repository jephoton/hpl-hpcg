# Current state

- **Project type:** solo
- **Scoping level:** `guided`
- **Completed milestones:** [M0 — Environment & verified CPU baselines](https://github.com/jephoton/hpl-hpcg/milestone/1) (closed: `#1`, `#2`, `#3`)
- **Active milestone:** M1 — GPU compute, power-capping & storage I/O (draft, pending approval)
- **Project board:** [hpl-hpcg board](https://github.com/users/jephoton/projects/4)
- **Active issue:** none in progress
- **Active decision records:** none yet (`docs/decisions/`)
- **Architecture:** [docs/architecture.md](docs/architecture.md)
- **M0 summary:** [docs/m0-cpu-bottlenecks.md](docs/m0-cpu-bottlenecks.md) (HPL `204.31` → `297.63 GFLOP/s`, HPCG `5.45` → `5.87 GFLOP/s`, STREAM `40.97 GB/s`)

## Relative milestone roadmap (~6 issues remaining)

Breadth-first sampler across the core NTU HPC-AI / Student Cluster Competition pillars:

- ~~**M0 — Environment & verified CPU baselines**~~ (done — 3 issues)
- **M1 — GPU compute, power-capping & storage I/O** (2 issues): GPU dense/bandwidth benchmark under wattage caps (`GFLOP/s` vs `GFLOP/s/W`); storage I/O benchmark with FIO.
- **M2 — Scientific app & AI workload sampler** (2 issues): compile, profile, and tune one real SCC scientific code (e.g. GROMACS or OpenFOAM); connect SCC power-capped AI workloads to prior InferBench work.
- **M3 — Cluster operations & synthesis** (2 issues): single-node Slurm job-script workflow; synthesis readthrough on multi-node scaling (InfiniBand, UCX) and decision on next depth areas.

## Next step

Approve the M1 milestone and its 2 draft issues to start the GPU compute & power-capping experiment.
