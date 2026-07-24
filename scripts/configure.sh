#!/usr/bin/env bash
# gn gen with LowRAM args
set -euo pipefail

export PATH="${DEPOT_TOOLS:-$HOME/depot_tools}:$PATH"
ROOT_SRC="${LOWRAM_SRC:-$HOME/chromium-src}"
SRC="$ROOT_SRC/src"
OUT="${LOWRAM_OUT:-out/LowRAM}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [[ ! -d "$SRC" ]]; then
  echo "Missing source tree" >&2
  exit 1
fi

mkdir -p "$SRC/$OUT"
cp "$REPO_ROOT/config/args.gn" "$SRC/$OUT/args.gn"

cd "$SRC"
gn gen "$OUT"
echo "Configured $SRC/$OUT"
gn args "$OUT" --list --short | head -40 || true
