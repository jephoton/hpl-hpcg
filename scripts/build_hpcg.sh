#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENDOR_DIR="${REPO_ROOT}/vendor"
SRC_DIR="${VENDOR_DIR}/hpcg"
BUILD_DIR="${REPO_ROOT}/build/hpcg"

mkdir -p "${VENDOR_DIR}" "${BUILD_DIR}"

if [[ ! -d "${SRC_DIR}" ]]; then
  git clone --depth 1 https://github.com/hpcg-benchmark/hpcg.git "${SRC_DIR}"
fi

cat > "${SRC_DIR}/setup/Make.Linux_MPI_OMP" <<'EOF'
SHELL        = /bin/sh
CD           = cd
CP           = cp
LN_S         = ln -fs
MKDIR        = mkdir -p
RM           = /bin/rm -f
TOUCH        = touch

TOPdir       = ..
SRCdir       = $(TOPdir)/src
INCdir       = $(TOPdir)/src
BINdir       = $(TOPdir)/bin

MPdir        =
MPinc        =
MPlib        =

HPCG_INCLUDES = -I$(INCdir) -I$(INCdir)/$(arch) $(MPinc)
HPCG_LIBS     =
HPCG_OPTS     =
HPCG_DEFS     = $(HPCG_OPTS) $(HPCG_INCLUDES)

CXX          = mpicxx
CXXFLAGS     = $(HPCG_DEFS) -O3 -fopenmp -march=native -ffast-math -ftree-vectorize
LINKER       = $(CXX)
LINKFLAGS    = $(CXXFLAGS)
ARCHIVER     = ar
ARFLAGS      = r
RANLIB       = echo
EOF

WORK_BUILD="${BUILD_DIR}/obj"
rm -rf "${WORK_BUILD}"
mkdir -p "${WORK_BUILD}"
(
  cd "${WORK_BUILD}"
  "${SRC_DIR}/configure" Linux_MPI_OMP
  make -j"$(nproc)"
)
cp "${WORK_BUILD}/bin/xhpcg" "${BUILD_DIR}/xhpcg"
echo "Built HPCG binary: ${BUILD_DIR}/xhpcg"
