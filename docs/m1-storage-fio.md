# M1 Storage I/O Analysis (FIO / IO500-Style Sampler)

Measured in WSL2 Ubuntu on the native Linux `ext4` virtual disk (`$HOME/.cache`, `512M` test file, `--ioengine=libaio`, `--direct=1` to bypass Linux page cache, `8s` per pattern, temporary files removed on exit). All verified runs are logged in [results/runs.jsonl](../results/runs.jsonl).

## FIO results (`ext4`, `--direct=1`)

| Label | Pattern | Block / QD | Bandwidth | IOPS | p95 Latency |
|---|---|---|---:|---:|---:|
| `fio-ext4-seq_read_1m` | Sequential Read | `1M` / `QD=16` | **`6,933.42 MB/s`** | `6,612` | `2.54 ms` |
| `fio-ext4-seq_write_1m` | Sequential Write | `1M` / `QD=16` | **`5,150.38 MB/s`** | `4,912` | `5.73 ms` |
| `fio-ext4-rand_read_4k` | Random 4K Read | `4K` / `QD=32` | `623.42 MB/s` | **`152,202`** | `0.28 ms` |
| `fio-ext4-rand_write_4k` | Random 4K Write | `4K` / `QD=32` | `612.04 MB/s` | **`149,423`** | `0.35 ms` |

## Mapping to SCC / IO500 workloads

- **Sequential 1M (`6.93 GB/s` read, `5.15 GB/s` write) → `ior-easy`:** Models large contiguous checkpoint writes, reading model weights, or streaming simulation snapshots. High throughput because the NVMe controller coalesces large transfers.
- **Random 4K (`0.62 GB/s`, `~150k IOPS`) → `ior-hard` / `mdtest`-style small I/O:** Models small random reads/writes and metadata-heavy access. Even at `152k IOPS`, small 4K blocks deliver **11.1× less bandwidth** than sequential 1M reads because per-op latency and I/O submission overhead dominate.
- **Note on WSL2 virtualization:** `--direct=1` bypasses the Linux guest page cache, though the Windows host OS still sits beneath WSL2's `.vhdx` virtual disk.

## Measured local memory & storage hierarchy (M0 + M1)

| Tier | Measured Bandwidth | Relative to GPU VRAM |
|---|---:|---:|
| **GPU VRAM** (CUDA STREAM Triad) | `442.74 GB/s` | `1×` |
| **CPU DDR RAM** (OpenMP STREAM Triad) | `40.97 GB/s` | `~11× slower` |
| **NVMe Sequential Read** (FIO 1M QD16) | `6.93 GB/s` | `~64× slower` |
| **NVMe Random 4K Read** (FIO 4K QD32) | `0.62 GB/s` | `~710× slower` |
