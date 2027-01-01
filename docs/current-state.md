# Current state

- **Project type:** solo
- **Scoping level:** `guided`
- **Completed milestones:**
  - [M0 — Environment & verified CPU baselines](https://github.com/jephoton/hpl-hpcg/milestone/1) (closed: `#1`, `#2`, `#3`)
  - [M1 — GPU compute, power-capping & storage I/O](https://github.com/jephoton/hpl-hpcg/milestone/2) (closed: `#6`, `#7`)
  - [M2 — Scientific app & AI workload sampler](https://github.com/jephoton/hpl-hpcg/milestone/3) (closed: `#10`, `#11`)
- **Active milestone:** [M3 — Cluster operations & multi-node synthesis](https://github.com/jephoton/hpl-hpcg/milestone/4)
- **Project board:** [hpl-hpcg board](https://github.com/users/jephoton/projects/4)
- **Active issue:** none in progress; [#14](https://github.com/jephoton/hpl-hpcg/issues/14) is `Ready`, [#15](https://github.com/jephoton/hpl-hpcg/issues/15) (`learning`) is `Backlog`
- **Active decision records:** none yet (`docs/decisions/`)
- **Architecture:** [docs/architecture.md](docs/architecture.md)
- **Summaries:** [docs/m0-cpu-bottlenecks.md](m0-cpu-bottlenecks.md) · [docs/m1-gpu-power-cap.md](m1-gpu-power-cap.md) · [docs/m1-storage-fio.md](m1-storage-fio.md) · [docs/m2-gromacs.md](m2-gromacs.md) · [docs/m2-ai-scc-bridge.md](m2-ai-scc-bridge.md)

## Relative milestone roadmap (2 issues remaining)

- ~~**M0 — Environment & verified CPU baselines**~~ (done — 3 issues)
- ~~**M1 — GPU compute, power-capping & storage I/O**~~ (done — 2 issues)
- ~~**M2 — Scientific app & AI workload sampler**~~ (done — 2 issues)
- **M3 — Cluster operations & multi-node synthesis** (2 issues): single-node Slurm job submission (`#14`, `Ready`); multi-node InfiniBand/UCX synthesis & next-step decision (`#15`, `Backlog`).

## Next step

Install `slurm-wlm` in WSL2 Ubuntu and start [#14](https://github.com/jephoton/hpl-hpcg/issues/14).
