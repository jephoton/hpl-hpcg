# M0 CPU Tuning & Roofline Comparison (HPL vs HPCG)

Measured in WSL2 Ubuntu on a 16-core / 32-thread `x86_64` CPU (`AVX2` + `FMA`, 1 NUMA node, 62 GiB RAM). All benchmark scores below passed official residual verification and are logged in [results/runs.jsonl](../results/runs.jsonl).

## Hardware ceilings

- **Memory bandwidth (STREAM Triad, 16 threads, ~480 MB working set):** **`40.97 GB/s`**
- **Theoretical FP64 compute peak (base clock ~2.42 GHz, 16 cores × 16 FP64 FLOP/cycle with AVX2+FMA):** **`~619 GFLOP/s`** (higher under short boost clocks)
- **Roofline ridge point:** `619 / 40.97 ≈ 15.1 FLOP/byte`. Any kernel doing fewer than ~15 FLOPs per byte loaded from RAM is memory-bandwidth-bound; above that, it is compute-bound.

## HPCG tuning (memory-bandwidth-bound)

| Label | Layout (`MPI × OpenMP`) | Global Grid | Binding | Verified GFLOP/s |
|---|---|---|---:|---:|
| `baseline` | `4 × 4` | `128×128×64` | default | `5.45` |
| `hpcg-4x4-bound` | `4 × 4` | `128×128×64` | 4 cores/rank | `4.95` |
| `hpcg-16x1-pure-mpi` | **`16 × 1`** | `256×128×128` | 1 core/rank | **`5.87`** |
| `hpcg-1x16-pure-omp` | `1 × 16` | `128×128×64` | unbound (16 threads) | `1.69` |

**Takeaways:**
1. **Why `16 × 1` beat `1 × 16` by 3.5×:** In reference HPCG, the Symmetric Gauss-Seidel (`SymGS`) smoother has a row-to-row dependency and runs single-threaded inside each MPI rank. With `1 × 16`, 15 cores sit idle during `SymGS`; splitting into `16` MPI ranks lets all 16 cores execute `SymGS` in parallel on independent subdomains.
2. **Why `5.87 GFLOP/s` is near the ceiling:** Sparse matrix-vector ops have an operational intensity of ~`0.15–0.20 FLOP/byte`. Multiplied by `40.97 GB/s`, the RAM-bandwidth ceiling is **`~6–8 GFLOP/s`**. No amount of extra CPU FLOP/s fixes HPCG without more memory bandwidth or algorithmic changes (e.g., multicolor/cache-blocked kernels).

## HPL tuning (compute-bound)

One lever changed per step from the `204.31 GFLOP/s` baseline (`N=10000`, `NB=128`, `4 × 4`):

| Label | `N` | `NB` | Layout (`MPI × OpenMP`, `P×Q`) | Time (s) | Verified GFLOP/s | Delta vs baseline |
|---|---:|---:|---|---:|---:|---:|
| `baseline` | `10000` | `128` | `4 × 4` (`2×2`) | `3.26` | `204.31` | — |
| `hpl-n20000-nb128-4x4` | `20000` | `128` | `4 × 4` (`2×2`, bound) | `21.44` | `248.79` | `+21.8%` |
| `hpl-n20000-nb192-4x4` | `20000` | `192` | `4 × 4` (`2×2`, bound) | `20.13` | `264.98` | `+29.7%` |
| `hpl-n20000-nb256-4x4` | `20000` | `256` | `4 × 4` (`2×2`, bound) | `20.42` | `261.25` | `+27.9%` |
| `hpl-n20000-nb192-1x16` | `20000` | `192` | `1 × 16` (`1×1`) | `23.03` | `231.60` | `+13.4%` |
| `hpl-n20000-nb192-16x1` | **`20000`** | **`192`** | **`16 × 1` (`4×4`, bound)** | **`17.92`** | **`297.63`** | **`+45.7%`** |

**Takeaways:**
1. **Bigger `N` (`10000` → `20000`, `+21.8%`):** Dense LU work scales as $O(N^3)$ while panel/communication overhead scales as $O(N^2)$, so a larger matrix spends more time inside `dgemm`.
2. **Block size `NB` (`192` won):** `NB=192` hit the best trade-off between `dgemm` cache reuse and panel load balance (`NB=256` regressed slightly).
3. **Pure MPI (`16 × 1`) beat hybrid (`4 × 4`) and pure OpenBLAS (`1 × 16`):** Single-threaded OpenBLAS per core avoids thread-pool synchronization inside each rank, while `4×4` MPI communicates over fast single-node shared memory.

## Bottom line

On the same 16 physical cores, tuned HPL (**`297.63 GFLOP/s`**) is **50.7× faster** than tuned HPCG (**`5.87 GFLOP/s`**). HPL reuses data heavily in cache (`dgemm`) and scales with FP64 compute; HPCG streams sparse data from RAM (`SpMV`/`SymGS`) and stops at the `40.97 GB/s` memory-bandwidth wall.
