# M1 GPU Compute, VRAM Bandwidth & Power-Cap Analysis

Measured in WSL2 Ubuntu using a native CUDA 12.4 / cuBLAS benchmark ([src/gpu_bench/gpu_bench.cu](../src/gpu_bench/gpu_bench.cu)) on a 16 GiB NVIDIA GPU (`compute_cap 8.9`), with live 100 ms `nvidia-smi` power sampling. All runs passed numerical correctness checks and are logged in [results/runs.jsonl](../results/runs.jsonl).

## GPU vs CPU Roofline ceilings

| Metric | CPU Best (M0, 16 cores) | GPU Default (`59.24 W` avg) | GPU / CPU |
|---|---:|---:|---:|
| **Memory Bandwidth** | `40.97 GB/s` (DDR RAM) | **`442.74 GB/s`** (VRAM) | **10.8×** |
| **FP64 Compute (HPL)** | `297.63 GFLOP/s` | **`510.23 GFLOP/s`** | **1.7×** |
| **FP32 Compute** | — | **`22,421.77 GFLOP/s`** (`22.4 TF/s`) | — |
| **FP16 Tensor Core (HPL-MxP / AI)** | — | **`119,080.16 GFLOP/s`** (`119.1 TF/s`) | **400×** (vs CPU FP64) |

**Hardware-selection takeaway:** Workstation/consumer `sm_89` GPUs have a 1:64 FP64:FP32 ratio, so GPU FP64 is only 1.7× faster than the 16-core CPU, whereas VRAM bandwidth is 10.8× higher and FP16 Tensor Cores reach `119 TFLOP/s`. Datacenter GPUs used in SCC HPL awards (e.g. H100/B200) include full-rate FP64 Tensor Cores specifically to close that FP64 gap.

## DVFS clock / power-cap sweep

Because NVIDIA's mobile workstation driver locks `nvidia-smi -pl` (`not supported in current scope`), power was controlled via graphics clock caps (`nvidia-smi -lgc 300,<MHz>`) and restored afterwards (`nvidia-smi -rgc`).

| Label | Max Clock | Avg Power | VRAM BW | FP64 GF/s | FP32 GF/s | FP16 GF/s | FP32 GF/s/W | FP16 GF/s/W |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `gpu-cap-900mhz` | `900 MHz` | `37.08 W` | `394.19 GB/s` | `239.21` | `13,043` | `64,617` | `351.8` | `1,742.6` |
| **`gpu-cap-1400mhz`** | **`1400 MHz`** | **`47.62 W`** | **`444.64 GB/s`** | `370.75` | `20,222` | `99,724` | **`424.7`** | **`2,094.2`** |
| `gpu-cap-1900mhz` | `1900 MHz` | `59.64 W` | `417.42 GB/s` | `502.27` | `22,439` | `118,364` | `376.2` | `1,984.6` |
| `gpu-default` | unlocked | `59.24 W` | `442.74 GB/s` | `510.23` | `22,422` | `119,080` | `378.5` | `2,010.1` |

## Why `1400 MHz` (`47.62 W`) is the efficiency knee

1. **Above the knee (`1400` → `1900 MHz` / default):** Power jumps `+25%` (`47.6 W` → `59.6 W`) while FP32 gains only `+11%` and VRAM bandwidth stays flat. Dynamic power scales roughly as $P \propto C V^2 f$, so higher boost clocks require higher voltage and yield diminishing FLOPs per watt.
2. **Below the knee (`1400` → `900 MHz`):** Throughput drops faster than total power because static/leakage and VRAM-controller power stay roughly constant, pulling efficiency down (`424.7` → `351.8 GFLOP/s/W`).
3. **SCC implication:** Under a fixed cluster wattage cap (e.g. 4,500 W), running more GPUs capped near their efficiency knee (`~1400 MHz` here) beats running fewer GPUs uncapped at maximum clock.
