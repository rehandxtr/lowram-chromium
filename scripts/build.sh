#!/usr/bin/env bash
# Build chrome target with memory-conscious ninja parallelism.
set -euo pipefail

export PATH="${DEPOT_TOOLS:-$HOME/depot_tools}:$PATH"
ROOT_SRC="${LOWRAM_SRC:-$HOME/chromium-src}"
SRC="$ROOT_SRC/src"
OUT="${LOWRAM_OUT:-out/LowRAM}"

# Auto-tune jobs from RAM (rough)
MEM_GB=$(awk '/MemTotal/ {printf "%d", $2/1024/1024}' /proc/meminfo 2>/dev/null || echo 8)
if [[ -n "${NINJA_JOBS:-}" ]]; then
  JOBS="$NINJA_JOBS"
elif (( MEM_GB <= 8 )); then
  JOBS=2
elif (( MEM_GB <= 16 )); then
  JOBS=4
else
  JOBS=8
fi

echo "Building with -j$JOBS (detected ~${MEM_GB}GB RAM)"
cd "$SRC"
# Use ninja directly for job control; autoninja may over-parallelize
ninja -C "$OUT" -j"$JOBS" chrome

echo "Binary: $SRC/$OUT/chrome"
