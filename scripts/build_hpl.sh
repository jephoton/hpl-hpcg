#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HPL_VERSION="2.3"
VENDOR_DIR="${REPO_ROOT}/vendor"
SRC_DIR="${VENDOR_DIR}/hpl-${HPL_VERSION}"
BUILD_DIR="${REPO_ROOT}/build/hpl"
TARBALL="${VENDOR_DIR}/hpl-${HPL_VERSION}.tar.gz"
URL="https://www.netlib.org/benchmark/hpl/hpl-${HPL_VERSION}.tar.gz"

mkdir -p "${VENDOR_DIR}" "${BUILD_DIR}"

if [[ ! -d "${SRC_DIR}" ]]; then
  if [[ ! -f "${TARBALL}" ]]; then
    curl -fsSL "${URL}" -o "${TARBALL}"
  fi
  tar -xzf "${TARBALL}" -C "${VENDOR_DIR}"
fi

cat > "${SRC_DIR}/Make.linux_openblas" <<EOF
SHELL        = /bin/sh
CD           = cd
CP           = cp
LN_S         = ln -s
MKDIR        = mkdir
RM           = /bin/rm -f
TOUCH        = touch

ARCH         = linux_openblas
TOPdir       = ${SRC_DIR}
INCdir       = \$(TOPdir)/include
BINdir       = \$(TOPdir)/bin/\$(ARCH)
LIBdir       = \$(TOPdir)/lib/\$(ARCH)
HPLlib       = \$(LIBdir)/libhpl.a

MPdir        =
MPinc        =
MPlib        =

LAdir        =
LAinc        =
LAlib        = -lopenblas

F2CDEFS      =
HPL_INCLUDES = -I\$(INCdir) -I\$(INCdir)/\$(ARCH) \$(LAinc) \$(MPinc)
HPL_LIBS     = \$(HPLlib) \$(LAlib) \$(MPlib) -lm
HPL_OPTS     = -DHPL_CALL_CBLAS
HPL_DEFS     = \$(F2CDEFS) \$(HPL_OPTS) \$(HPL_INCLUDES)

CC           = mpicc
CCNOOPT      = \$(HPL_DEFS)
CCFLAGS      = \$(HPL_DEFS) -fomit-frame-pointer -O3 -funroll-loops -march=native
LINKER       = mpicc
LINKFLAGS    = \$(CCFLAGS)
ARCHIVER     = ar
ARFLAGS      = r
RANLIB       = echo
EOF

make -C "${SRC_DIR}" arch=linux_openblas -j"$(nproc)"
cp "${SRC_DIR}/bin/linux_openblas/xhpl" "${BUILD_DIR}/xhpl"
echo "Built HPL binary: ${BUILD_DIR}/xhpl"
