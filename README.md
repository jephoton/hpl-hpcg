# hpl-hpcg

A hands-on local HPC-AI lab replicating the core pillars of Student Cluster Competitions (SC, ISC, ASC, APAC HPC-AI) as practiced by the NTU HPC-AI team, built and verified in WSL2 Ubuntu (16c/32t CPU, 62 GiB RAM, 16 GiB NVIDIA GPU, NVMe).

## Verified highlights ([results/runs.jsonl](results/runs.jsonl))

| Pillar | Benchmark | Baseline | Tuned / Peak | Writeup |
|---|---|---:|---:|---|
| **Dense CPU compute** | HPL 2.3 (OpenBLAS) | `204.31 GFLOP/s` | **`297.63 GFLOP/s`** (`+45.7%`) | [docs/m0-cpu-bottlenecks.md](docs/m0-cpu-bottlenecks.md) |
| **Sparse CPU memory** | HPCG 3.1 (MPI + OpenMP) | `5.45 GFLOP/s` | **`5.87 GFLOP/s`** (`40.97 GB/s` RAM wall) | [docs/m0-cpu-bottlenecks.md](docs/m0-cpu-bottlenecks.md) |
| **GPU compute & power-cap** | Native CUDA/cuBLAS (`gpu_bench.cu`) | `378.5` FP32 GF/s/W (`59.2 W`) | **`424.7` FP32 / `2,094` FP16 GF/s/W** (`1400 MHz`, `47.6 W`, `444.6 GB/s` VRAM) | [docs/m1-gpu-power-cap.md](docs/m1-gpu-power-cap.md) |
| **Storage I/O** | FIO (`ext4`, `--direct=1`) | `623 MB/s` (`4K` rand, `152k IOPS`) | **`6,933 MB/s`** (`1M` seq read) | [docs/m1-storage-fio.md](docs/m1-storage-fio.md) |
| **Scientific app** | GROMACS 2024.4 (CUDA + cuFFT) | `35.51 ns/day` (CPU `16t`) | **`435.72 ns/day`** (`12.3×`, GPU-resident) | [docs/m2-gromacs.md](docs/m2-gromacs.md) |
| **AI serving bridge** | InferBench → SCC power-cap | `418.3 tok/s` (`llama.cpp`) | **`742.2 tok/s`** (`vLLM`) · `1400 MHz` preserves decode VRAM | [docs/m2-ai-scc-bridge.md](docs/m2-ai-scc-bridge.md) |
| **Cluster scheduling** | Slurm `25.11` (`sbatch`) | — | Verified `hpl.sbatch` (`251.1 GF/s`) & `gromacs.sbatch` (`435.7 ns/day`) | [docs/m3-slurm.md](docs/m3-slurm.md) |

## Quick start (WSL2 Ubuntu)

```bash
# 1. Run parser unit tests (14 tests)
python3 -m unittest discover -s tests -v

# 2. Build & run CPU HPL / HPCG
bash scripts/build_hpl.sh && bash scripts/run_hpl.sh
bash scripts/build_hpcg.sh && bash scripts/run_hpcg.sh

# 3. Build & run native CUDA/cuBLAS benchmark
bash scripts/build_gpu_bench.sh && bash scripts/run_gpu_bench.sh gpu-default

# 4. Run 4-pattern FIO storage benchmark (native ext4, --direct=1)
bash scripts/run_fio.sh

# 5. Build & run GROMACS 2024.4 with CUDA
bash scripts/build_gromacs.sh && bash scripts/run_gromacs.sh gmx-gpu "-nb gpu -pme gpu -update gpu -ntmpi 1 -ntomp 8 -pin on"

# 6. Submit via single-node Slurm
sudo bash scripts/setup_slurm_local.sh
sbatch --wait scripts/slurm/hpl.sbatch
sbatch --wait scripts/slurm/gromacs.sbatch
```

## Documentation

- Architecture & system boundary: [docs/architecture.md](docs/architecture.md)
- Current state & roadmap: [docs/current-state.md](docs/current-state.md)
- Multi-node synthesis: [docs/m3-synthesis.md](docs/m3-synthesis.md)
