#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${REPO_ROOT}/build/gpu"
mkdir -p "${BUILD_DIR}"

nvcc -O3 "${REPO_ROOT}/src/gpu_bench/gpu_bench.cu" -lcublas -o "${BUILD_DIR}/gpu_bench"
echo "Built GPU benchmark binary: ${BUILD_DIR}/gpu_bench"
