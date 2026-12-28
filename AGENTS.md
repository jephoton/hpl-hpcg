# Project instructions

Issue-based workflow: on

## Goal

A solo learning lab to explore what the NTU HPC-AI team does in Student Cluster Competitions (SC, ISC, ASC, APAC HPC-AI) at a hands-on, breadth-first level: HPL, HPCG, power-capped GPU compute, storage I/O, scientific applications, AI workloads, and cluster job workflows.

## Environment

- Benchmarks compile and run in Linux (WSL2 Ubuntu on a local workstation with an NVIDIA GPU).
- Keep repository files portable: use repository-relative paths or `$HOME`, and keep host-specific details (machine names, user paths, serials) out of committed files.
- Keep compiled third-party benchmark binaries and large raw run artifacts out of git (see `.gitignore`); commit scripts, configs, small verified summaries, and docs.

## Workflow and handoff docs

- Architecture and system boundary: `docs/architecture.md`
- Current state, scoping level, and active links: `docs/current-state.md`
- Consequential design choices: `docs/decisions/`
- Work in flight (issues, milestones, board): GitHub (`jephoton/hpl-hpcg`)
