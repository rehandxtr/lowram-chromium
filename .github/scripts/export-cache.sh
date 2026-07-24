#!/bin/bash
set -euxo pipefail
ARCH="${ARCH:-x86_64}"
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_TAR="${BASE}/.github/cache/build-cache-${ARCH}.tar.zst"
cd "$BASE"
[ -d build ] || { echo "no build/ dir"; exit 1; }
mkdir -p "$(dirname "$CACHE_TAR")"
# Drop download tarball from cache to save artifact size
rm -rf build/download_cache || true
tar -cf - build | zstd -f -T0 -3 -o "${CACHE_TAR}"
ls -lh "${CACHE_TAR}"
