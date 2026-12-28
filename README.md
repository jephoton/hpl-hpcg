# hpl-hpcg

A local hands-on learning lab replicating the core pillars of Student Cluster Competitions (SC, ISC, ASC, APAC HPC-AI) as practiced by the NTU HPC-AI team:

- **Synthetic compute & memory benchmarks:** HPL (dense compute-bound) and HPCG (sparse memory-bound)
- **GPU & power-cap optimization:** throughput vs performance-per-watt under wattage limits
- **Storage I/O:** FIO / IO500-style I/O benchmarking
- **Scientific & AI workloads:** building, profiling, and tuning a real scientific code (e.g. GROMACS or OpenFOAM) alongside AI inference benchmarks
- **Cluster operations:** Slurm job scripts, reproducible build/run pipelines, and multi-node scaling concepts

## Documentation

- Architecture: [docs/architecture.md](docs/architecture.md)
- Current state & roadmap: [docs/current-state.md](docs/current-state.md)
- Decision records: `docs/decisions/`
