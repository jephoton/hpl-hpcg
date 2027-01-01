# M2 AI Workload Bridge: InferBench to Student Cluster Competitions

Modern Student Cluster Competitions (ISC 2026 LLM inference, SC MLPerf Inference, APAC HPC-AI) evaluate AI serving throughput (`tok/s` or `samples/s`) under strict latency SLOs and cluster wattage caps. This note connects prior verified measurements from [InferBench](https://github.com/jephoton/inferbench) (run on the same 16 GiB `sm_89` GPU in WSL2) to the M0/M1 hardware measurements in this lab.

## 1. Mapping InferBench regimes onto the M0/M1 Roofline

| InferBench Regime | Dominant Operation | Hardware Bottleneck | M0/M1 Lab Parallel | Measured Ceiling (This GPU) |
|---|---|---|---|---|
| **`prefill_queueing`** (`vLLM` 3B BF16, `C*=11`, `551.7 tok/s`) | Batched prompt attention + dense linear layers | **Compute-bound** (FP16/BF16 Tensor Cores) | **HPL** (`297.6 GFLOP/s` CPU) / **GPU FP16** | `119.1 TFLOP/s` FP16 |
| **`decode_bandwidth`** (`llama.cpp` 3B F16, `C*=4`, `186.5 tok/s`) | Token-by-token weight streaming (1 token/req/step) | **VRAM bandwidth-bound** (low arithmetic intensity) | **HPCG** (`5.87 GFLOP/s` CPU) / **VRAM Triad** | `442.7 GB/s` VRAM |
| **`kv_cache_saturation`** (`vLLM` 7B FP8 long prompt, `92.6%` KV) | KV-cache memory pressure forcing preemption/swapping | **VRAM capacity-bound** (and PCIe/RAM spill) | **Memory hierarchy** (`442.7` VRAM → `41.0 GB/s` RAM) | `16 GiB` VRAM |

## 2. Quantization & engine choice as SCC tuning levers

From InferBench's controlled `C = 1..16` sweeps (`128` prompt words, `64` max tokens):

- **Serving engine (`vLLM` `742.2 tok/s` vs `llama.cpp` `418.3 tok/s` on 3B):** Continuous batching and PagedAttention convert low-intensity single-request decode into higher-batch matrix operations, moving execution rightward on the Roofline toward the Tensor Core ceiling.
- **Quantization (`Qwen2.5-7B-FP8` `548.2 tok/s` in `13.8 GiB` VRAM):** Halving weight precision from 16-bit to 8-bit cuts bytes moved per decode token by `2×` — effectively doubling decode throughput against the `442.7 GB/s` VRAM wall while keeping a 7B model inside 16 GiB VRAM.

## 3. Why the M1 `1400 MHz` efficiency knee is a superpower for LLM decode

From [docs/m1-gpu-power-cap.md](m1-gpu-power-cap.md):

| GPU Cap | Avg Power | VRAM Bandwidth | FP16 Tensor Core | FP16 Efficiency |
|---|---:|---:|---:|---:|
| `Default` | `59.24 W` | `442.74 GB/s` | `119.1 TFLOP/s` | `2,010 GF/s/W` |
| **`1400 MHz`** | **`47.62 W` (`-19.6%`)** | **`444.64 GB/s` (`100.4%`)** | `99.7 TFLOP/s` (`83.7%`) | **`2,094 GF/s/W`** |

Because GPU core frequency (`-lgc 300,1400`) lowers SM clocks and voltage ($P \propto C V^2 f$) **without slowing down GDDR VRAM clocks**, capping core clocks to the `1400 MHz` knee leaves VRAM bandwidth **100% intact (`444.64 GB/s`)** while saving ~`20%` power:

- **Decode-heavy serving (low batch / long output):** Nearly **zero throughput loss** at `-20%` wattage → large `tok/s/W` gain.
- **Prefill-heavy serving (long prompts / high batch):** Drops ~`16%` peak FP16 compute while saving ~`20%` wattage → still a net `tok/s/W` gain (`+4.2%`).
- **SCC cluster takeaway:** Under a fixed competition wattage budget (e.g. `4,500 W`), pairing FP8 quantization + continuous batching (`vLLM`) + GPU core clock capping near the DVFS knee lets a team run more GPUs concurrently and win both raw `tok/s` (total cluster throughput) and `tok/s/W` while staying inside TTFT/ITL SLOs.

*Note on scope:* Rather than duplicating the `vLLM` / `llama.cpp` server setup already verified in `jephoton/inferbench`, this M2 bridge synthesizes the verified InferBench sweeps with our M1 native CUDA power-cap measurements.
