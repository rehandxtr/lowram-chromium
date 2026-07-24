#!/usr/bin/env bash
# Copy bundled filter lists next to chrome binary (DIR_EXE/adblock).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-}"
if [[ -z "$OUT" ]]; then
  OUT="${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}/out/Default"
fi
mkdir -p "$OUT/adblock"
cp -a "$ROOT/adblock/lists/bundled_domains.txt" \
      "$ROOT/adblock/lists/bundled_path_keywords.txt" \
      "$ROOT/adblock/lists/MANIFEST.txt" \
      "$OUT/adblock/"
echo "Shipped adblock lists to $OUT/adblock ($(wc -l < "$OUT/adblock/bundled_domains.txt") domains)"
