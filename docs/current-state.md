# Current state

- **Project type:** solo
- **Scoping level:** `guided`
- **Completed milestones:**
  - [M0 — Environment & verified CPU baselines](https://github.com/jephoton/hpl-hpcg/milestone/1) (closed: `#1`, `#2`, `#3`)
  - [M1 — GPU compute, power-capping & storage I/O](https://github.com/jephoton/hpl-hpcg/milestone/2) (closed: `#6`, `#7`)
- **Active milestone:** [M2 — Scientific app & AI workload sampler](https://github.com/jephoton/hpl-hpcg/milestone/3)
- **Project board:** [hpl-hpcg board](https://github.com/users/jephoton/projects/4)
- **Active issue:** none in progress; [#10](https://github.com/jephoton/hpl-hpcg/issues/10) (`learning`) is `Ready`, [#11](https://github.com/jephoton/hpl-hpcg/issues/11) is `Backlog`
- **Active decision records:** none yet (`docs/decisions/`)
- **Architecture:** [docs/architecture.md](docs/architecture.md)
- **Summaries:** [docs/m0-cpu-bottlenecks.md](m0-cpu-bottlenecks.md) · [docs/m1-gpu-power-cap.md](m1-gpu-power-cap.md) · [docs/m1-storage-fio.md](m1-storage-fio.md)

## Relative milestone roadmap (4 issues remaining)

- ~~**M0 — Environment & verified CPU baselines**~~ (done — 3 issues)
- ~~**M1 — GPU compute, power-capping & storage I/O**~~ (done — 2 issues)
- **M2 — Scientific app & AI workload sampler** (2 issues): GROMACS molecular dynamics (`#10`, `Ready`); InferBench-to-SCC power-capped AI bridge (`#11`, `Backlog`).
- **M3 — Cluster operations & synthesis** (2 issues): single-node Slurm job-script workflow; multi-node InfiniBand/UCX synthesis readthrough & final decision.

## Next step

Start [#10](https://github.com/jephoton/hpl-hpcg/issues/10) (`learning`): user chooses whether to compile GROMACS from source with CUDA (for CPU vs GPU comparison) or install prebuilt `apt` GROMACS (CPU-only) and which tuning levers to test.
