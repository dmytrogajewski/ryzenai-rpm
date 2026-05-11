#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TOPDIR="${PROJECT_ROOT}/build/rpmbuild"
SOURCEDIR="${TOPDIR}/SOURCES"
DOWNLOAD_DIR="${PROJECT_ROOT}/downloads"
RYZENAI_VERSION="${RYZENAI_VERSION:-1.7.1}"
XRT_VERSION="${XRT_VERSION:-202610.2.21.75}"
XRT_PLUGIN_VERSION="${XRT_PLUGIN_VERSION:-2.21.260102.53}"

declare -a payload_order=(
    "ryzen_ai-${RYZENAI_VERSION}.tgz RYZEN_AI_TARBALL"
    "xrt_${XRT_VERSION}_24.04-amd64-base.deb XRT_BASE_DEB"
    "xrt_${XRT_VERSION}_24.04-amd64-base-dev.deb XRT_BASE_DEV_DEB"
    "xrt_${XRT_VERSION}_24.04-amd64-npu.deb XRT_NPU_DEB"
    "xrt_plugin.${XRT_PLUGIN_VERSION}.release_24.04-amd64-amdxdna.deb XRT_PLUGIN_DEB"
)

usage() {
    cat >&2 <<EOF
Usage: $(basename "$0")

Required environment variables:
  RYZEN_AI_TARBALL       Absolute path to ryzen_ai-${RYZENAI_VERSION}.tgz
  XRT_BASE_DEB           Absolute path to xrt_${XRT_VERSION}_24.04-amd64-base.deb
  XRT_BASE_DEV_DEB       Absolute path to xrt_${XRT_VERSION}_24.04-amd64-base-dev.deb
  XRT_NPU_DEB            Absolute path to xrt_${XRT_VERSION}_24.04-amd64-npu.deb
  XRT_PLUGIN_DEB         Absolute path to xrt_plugin.${XRT_PLUGIN_VERSION}.release_24.04-amd64-amdxdna.deb

Alternatively, place the files in:
  ${DOWNLOAD_DIR}
EOF
}

if [[ $# -gt 0 ]]; then
    usage
    exit 1
fi

mkdir -p "${SOURCEDIR}"
mkdir -p "${DOWNLOAD_DIR}"

for entry in "${payload_order[@]}"; do
    dest="${entry%% *}"
    var="${entry##* }"
    if [[ -f "${SOURCEDIR}/${dest}" ]]; then
        echo "Already staged ${SOURCEDIR}/${dest}"
        continue
    fi
    src=""
    if [[ -n "${!var:-}" ]]; then
        src="${!var}"
    elif [[ -f "${DOWNLOAD_DIR}/${dest}" ]]; then
        src="${DOWNLOAD_DIR}/${dest}"
    fi
    if [[ -z "${src}" ]]; then
        echo "error: set ${var} or place ${dest} in ${DOWNLOAD_DIR}" >&2
        usage
        exit 1
    fi
    if [[ ! -f "${src}" ]]; then
        echo "error: source file ${src} not found" >&2
        exit 1
    fi
    install -m 0644 "${src}" "${SOURCEDIR}/${dest}"
    echo "Staged ${SOURCEDIR}/${dest}"
done

