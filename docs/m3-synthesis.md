# M3 Synthesis: From Single-Node Lab to Multi-Node SCC Clusters

This synthesis connects every verified measurement from M0–M3 ([results/runs.jsonl](../results/runs.jsonl)) to the multi-node hardware and networking concepts used by Student Cluster Competition teams (SC, ISC, ASC, APAC HPC-AI).

## 1. Consolidated lab results (16c/32t CPU · 62 GiB RAM · 16 GiB GPU · NVMe · WSL2)

| Pillar | Benchmark / Tool | Baseline | Tuned / Peak | Key Bottleneck & Lesson |
|---|---|---:|---:|---|
| **Dense CPU compute** | HPL 2.3 (OpenBLAS) | `204.31 GF/s` (`N=10k, 4×4`) | **`297.63 GF/s`** (`+45.7%`, `N=20k, NB=192, 16×1`) | Compute-bound (`dgemm` in cache); bigger `N`, `NB=192`, and `16×1` pinned ranks won. |
| **Sparse CPU memory** | HPCG 3.1 (MPI+OMP) | `5.45 GF/s` (`4×4`) | **`5.87 GF/s`** (`16×1`) vs `1.69` (`1×16`) | Bound by `40.97 GB/s` DDR RAM (~50× slower than HPL); `1×16` left 15 cores idle in serial `SymGS`. |
| **GPU compute & DVFS** | Native CUDA/cuBLAS (`gpu_bench.cu`) | `59.24 W` (`378.5` FP32 GF/s/W) | **`1400 MHz` / `47.62 W`** (`424.7` FP32, `2,094` FP16 GF/s/W) | Efficiency knee: `-20%` power while keeping `90%` FP32, `84%` FP16, and `100%` VRAM (`444.6 GB/s`). |
| **Storage I/O** | FIO (`ext4`, `--direct=1`) | `623 MB/s` (`4K` rand, `152k IOPS`) | **`6,933 MB/s`** (`1M` seq read) | `Bandwidth = IOPS × Block Size`; `--direct=1` avoids OS RAM cache inflation. |
| **Scientific MD app** | GROMACS 2024.4 (CUDA+cuFFT) | `35.51 ns/day` (CPU `16t`) | **`435.72 ns/day`** (`12.3×`, GPU-resident via Slurm) | Multi-stage offload (`-nb`, `-pme`, `-update gpu`); eliminating PCIe round-trips added `+51%`. |
| **AI serving (bridge)** | InferBench (`vLLM` / `llama.cpp`) | `418.3 tok/s` (`llama.cpp` 3B) | **`742.2 tok/s`** (`vLLM` 3B) · `548.2` (`7B-FP8`) | Prefill = compute-bound (TTFT); Decode = VRAM-bound (ITL, untouched at `1400 MHz`!). |
| **Cluster scheduling** | Slurm `25.11` (`sbatch`) | Job 1 failed (`--ntasks=1`) | **Jobs 2 & 3 verified** (`251.1 GF/s` HPL, `435.7 ns/day` GMX) | Match `#SBATCH --ntasks` to MPI ranks and `--cpus-per-task` to OpenMP threads. |

## 2. What changes on a real multi-node SCC cluster (4–8 servers)

The single-node physics you measured stays true on every server, and four multi-node layers sit on top of it:

1. **Interconnect replaces local shared memory (InfiniBand + UCX):**
   - Locally, `16 MPI × 1 OpenMP` won HPL and HPCG because MPI ranks talked over local RAM.
   - Across 4–8 servers, MPI messages (`MPI_Bcast`, `MPI_Allreduce`, halo exchanges) cross a physical **InfiniBand** (200–400 Gb/s, ~1–2 µs latency) fabric via **UCX**.
   - Too many MPI ranks per node multiply network messages and duplicate halo buffers, so **hybrid `MPI × OpenMP`** (e.g. `--ntasks-per-node=4 --cpus-per-task=16`) becomes preferable.
2. **GPUDirect RDMA & NVLink (skipping the CPU between GPUs):**
   - Just as GROMACS `-update gpu` gave `+51%` by avoiding CPU↔GPU PCIe copies inside one server, multi-node GPU codes use **NVLink** (inside a server) and **GPUDirect RDMA / NCCL** (across InfiniBand) so GPUs transfer tensors directly between VRAMs without staging through CPU RAM.
3. **Parallel filesystems (Lustre / BeeGFS / GPFS) replace local ext4:**
   - Instead of one NVMe drive, clusters stripe large files across many storage servers (`OST`s). Tuning stripe count and stripe size for `ior-easy` (sequential) vs `mdtest` (metadata servers, `MDS`) mirrors our `1M` vs `4K` FIO trade-off at cluster scale.
4. **Cluster-wide power budgeting (3,000–4,500 W wall cap):**
   - Total cluster score is roughly `Wattage Budget × Performance per Watt`. Running more GPUs capped at their DVFS efficiency knee (like our `1400 MHz` point) beats running fewer GPUs uncapped at peak voltage.

## 3. Personal reflection & next-step decision

- **Overall interest:** ~`7.5/10` for competitive HPC-AI (compared to `9/10` for self-directed personal software/AI projects).
- **Understanding after the ~7-hour breadth-first tour:** The big-picture hardware pipeline (storage → RAM → CPU → PCIe → VRAM → GPU) and relative comparisons make sense, while ~50% of the lower-level tuning details are still settling and would become intuitive through longer hands-on practice.
- **Next-step decision:** Open to giving NTU HPC-AI a shot (e.g. attending recruitment/training or contributing on the AI/LLM inference or GPU benchmarking track) rather than ruling it out due to the team's competitive track record. No immediate deeper multi-node cloud spend planned; keep this repo as a reproducible reference lab.
