# M2 Scientific Application: GROMACS 2024.4 Molecular Dynamics

Compiled GROMACS `2024.4` from source in WSL2 Ubuntu with `gcc-13`/`g++-13`, CUDA `12.4` (`sm_89`), `cuFFT`, `AVX2_256` SIMD, thread-MPI, and OpenMP ([scripts/build_gromacs.sh](../scripts/build_gromacs.sh)).

Benchmark system: self-contained `8×8×8 nm` SPC/E water box (~50,000 atoms, Verlet cutoff, PME electrostatics, 2 fs timestep, steepest-descent energy minimized before MD; generated reproducibly by [scripts/run_gromacs.sh](../scripts/run_gromacs.sh)). All verified runs are logged in [results/runs.jsonl](../results/runs.jsonl).

## CPU-only vs GPU-offload ladder

| Label | `-nb` | `-pme` | `-update` | CPU Threads | Throughput (`ns/day`) | Speedup vs CPU |
|---|---|---|---|---:|---:|---:|
| `gmx-cpu-16t` | CPU | CPU | CPU | 16 | `35.51` | `1.0×` |
| `gmx-gpu-nb-only` | **GPU** | CPU | CPU | 8 | `190.30` | `5.4×` |
| `gmx-gpu-nb-pme` | **GPU** | **GPU** | CPU | 8 | `273.71` | `7.7×` |
| `gmx-gpu-resident-8t` | **GPU** | **GPU** | **GPU** | 8 | `412.37` | `11.6×` |
| **`gmx-gpu-resident-16t`** | **GPU** | **GPU** | **GPU** | **16** | **`418.82`** | **`11.8×`** |

## Why tuning a real scientific app differs from HPL/HPCG

1. **Multi-stage pipeline, not one kernel:** Each 2 fs MD timestep combines short-range pair forces (`NB`), long-range 3D FFTs (`PME`), and coordinate/constraint integration (`Update`). Tuning means moving the *bottleneck stage* off the slower processor rather than just sweeping one block size.
2. **FP32 GPU acceleration (`35.5` → `190.3` → `273.7 ns/day`):** Unlike HPL (FP64, where this workstation GPU was only `1.7×` faster than the CPU), GROMACS runs in mixed/single precision (FP32), where this GPU delivers `22.4 TFLOP/s` (M1) — driving a `7.7×` speedup once both `NB` and `PME` (`cuFFT`) move to the GPU.
3. **Eliminating PCIe round-trips (`273.7` → `412.4 ns/day`, `+51%`):** Adding `-update gpu` keeps atomic coordinates and constraints resident in GPU VRAM (`442.7 GB/s`) instead of copying forces/positions across PCIe every timestep.
4. **Amdahl's Law on CPU threads (`412.4` → `418.8 ns/day`, `+1.6%`):** Once the simulation is GPU-resident, doubling CPU threads from `8` to `16` barely changes throughput because the GPU is now the sole bottleneck.
5. **Real-world build & physics gotchas encountered:**
   - CUDA `12.4` requires `gcc-13`/`g++-13` as host compiler on Ubuntu `26.04` (default `g++-15` is unsupported).
   - Tiled water boxes need steepest-descent energy minimization (`integrator = steep`) before MD to relax overlapping box-seam atoms.
   - Fast GPU runs require enough steps (`-nsteps 30000`) for GROMACS's dynamic PME load balancer to finish before `-resethway` resets timing counters.
