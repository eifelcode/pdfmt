#!/usr/bin/env bash
# =====================================================================================================================
# Script: install-bash.sh
#
# Description:
# Builds a given Bash version from the source (https://ftp.gnu.org/gnu/bash/) and installs it below a prefix. It is used
# by tools/ci-local.sh to test pdfmt with the oldest supported Bash (4.3). The CI does not use it: building Bash for every
# run is not worth it, the check is part of the release process (.github/RELEASE.md).
#
# The checksum of the downloaded source is verified; only versions with a known checksum can be installed.
#
# Requirements: curl, tar, gcc, make
#
# Usage:
# tools/install-bash.sh <version> <prefix>
#
# Example:
# tools/install-bash.sh 4.3 /opt/bash      # installs /opt/bash/bin/bash
# =====================================================================================================================
set -euo pipefail

# sha256 of the source archives (bash-<version>.tar.gz) published by GNU
declare -A CHECKSUMS=(
    ["4.3"]="afc687a28e0e24dc21b988fa159ff9dbcf6b7caa92ade8645cc6d5605cd024d4"
    ["5.3"]="0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba"
)

function main()
{
    if (( $# < 2 )); then
        echo "Usage:   $0 <version> <prefix>" >&2
        echo "Example: $0 4.3 /opt/bash" >&2
        return 1
    fi

    local -r version="${1}"
    local -r prefix="${2}"

    if [[ -z "${CHECKSUMS[${version}]:-}" ]]; then
        echo "ERROR: No checksum is known for Bash ${version}. Known versions: ${!CHECKSUMS[*]}" >&2
        return 1
    fi

    # (global, because the trap runs after the function)
    WORK_DIR="$(mktemp -d)"
    trap 'rm -rf -- "${WORK_DIR}"' EXIT

    curl -fsSL --retry 3 -o "${WORK_DIR}/bash.tar.gz" "https://ftp.gnu.org/gnu/bash/bash-${version}.tar.gz"
    echo "${CHECKSUMS[${version}]}  ${WORK_DIR}/bash.tar.gz" | sha256sum -c -

    tar -C "${WORK_DIR}" -xzf "${WORK_DIR}/bash.tar.gz"

    (
        cd "${WORK_DIR}/bash-${version}"
        ./configure --prefix="${prefix}" --without-bash-malloc >"${WORK_DIR}/configure.log" 2>&1
        make -j"$(nproc)" >"${WORK_DIR}/make.log" 2>&1
        make install >"${WORK_DIR}/install.log" 2>&1
    ) || {
        tail -n 30 "${WORK_DIR}/configure.log" "${WORK_DIR}/make.log" 2>/dev/null
        return 1
    }

    "${prefix}/bin/bash" --version | head -n 1
}

main "$@"
