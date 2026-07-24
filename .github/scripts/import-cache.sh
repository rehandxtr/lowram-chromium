#!/bin/bash
set -euxo pipefail
ARCH="${ARCH:-x86_64}"
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_TAR="${BASE}/.github/cache/build-cache-${ARCH}.tar.zst"
# free space while extracting
bash "${BASE}/.github/scripts/free-disk.sh" || true
zstd -d -c "${CACHE_TAR}" | tar -xf - -C "${BASE}"
rm -f "${CACHE_TAR}"
df -h
