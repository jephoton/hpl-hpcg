#!/usr/bin/env bash
set -euo pipefail

GMX_VERSION="2024.4"
WORK_ROOT="${HOME}/.cache/hpl-hpcg-gromacs"
INSTALL_PREFIX="${HOME}/.local/gromacs-${GMX_VERSION}"
TARBALL="${WORK_ROOT}/gromacs-${GMX_VERSION}.tar.gz"
SRC_DIR="${WORK_ROOT}/gromacs-${GMX_VERSION}"
BUILD_DIR="${WORK_ROOT}/build-${GMX_VERSION}"
URL="https://ftp.gromacs.org/gromacs/gromacs-${GMX_VERSION}.tar.gz"

mkdir -p "${WORK_ROOT}"

if [[ -x "${INSTALL_PREFIX}/bin/gmx" ]]; then
  echo "GROMACS already installed at ${INSTALL_PREFIX}/bin/gmx"
  exit 0
fi

if [[ ! -d "${SRC_DIR}" ]]; then
  if [[ ! -f "${TARBALL}" ]]; then
    curl -fsSL "${URL}" -o "${TARBALL}"
  fi
  tar -xzf "${TARBALL}" -C "${WORK_ROOT}"
fi

# CUDA 12.4 supports GCC <= 13; prefer gcc-13/g++-13 if present
CC_BIN="${CC:-$(command -v gcc-13 || command -v gcc)}"
CXX_BIN="${CXX:-$(command -v g++-13 || command -v g++)}"

rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"

cmake -S "${SRC_DIR}" -B "${BUILD_DIR}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER="${CC_BIN}" \
  -DCMAKE_CXX_COMPILER="${CXX_BIN}" \
  -DCMAKE_CUDA_HOST_COMPILER="${CXX_BIN}" \
  -DCMAKE_CUDA_ARCHITECTURES=89 \
  -DGMX_GPU=CUDA \
  -DGMX_SIMD=AVX2_256 \
  -DGMX_MPI=OFF \
  -DGMX_THREAD_MPI=ON \
  -DGMX_OPENMP=ON \
  -DGMX_BUILD_OWN_FFTW=ON \
  -DGMX_REGRESSIONTEST_DOWNLOAD=OFF \
  -DCMAKE_INSTALL_PREFIX="${INSTALL_PREFIX}"

cmake --build "${BUILD_DIR}" -j"$(nproc)"
cmake --install "${BUILD_DIR}"
echo "Built GROMACS with CUDA: ${INSTALL_PREFIX}/bin/gmx"
