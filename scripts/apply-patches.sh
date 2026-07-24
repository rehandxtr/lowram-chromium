#!/usr/bin/env bash
# Apply documentation patches and generate runtime/policy injection helpers.
# Full-context C++ hunks need refreshing per Chromium version; we apply what we can
# and always inject the domain list + prefs defaults via helper files.
set -euo pipefail

SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-src}/src}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$REPO_ROOT/patch-apply.log"
: > "$LOG"

if [[ ! -d "$SRC" ]]; then
  echo "Source not found: $SRC" >&2
  exit 1
fi

apply_series() {
  local dir="$1"
  local series="$dir/series"
  [[ -f "$series" ]] || return 0
  while IFS= read -r p || [[ -n "$p" ]]; do
    [[ -z "$p" || "$p" =~ ^# ]] && continue
    [[ "$p" == *.md ]] && continue
    local patch="$dir/$p"
    if [[ ! -f "$patch" ]]; then
      echo "MISSING $patch" | tee -a "$LOG"
      continue
    fi
    # Skip pure documentation patches (no +++ lines)
    if ! grep -q '^+++' "$patch" 2>/dev/null; then
      echo "SKIP-DOC $p (intent-only marker; refresh against your tag)" | tee -a "$LOG"
      continue
    fi
    if git -C "$SRC" apply --check "$patch" 2>>"$LOG"; then
      git -C "$SRC" apply "$patch"
      echo "OK $p" | tee -a "$LOG"
    else
      echo "FAIL $p (needs refresh for this Chromium version)" | tee -a "$LOG"
    fi
  done < "$series"
}

apply_series "$REPO_ROOT/patches/privacy"
apply_series "$REPO_ROOT/patches/lowmem"
apply_series "$REPO_ROOT/patches/disable-features"

# Install domain blocklist into tree for packaging / extensions
mkdir -p "$SRC/lowram"
cp "$REPO_ROOT/config/domain-blocklist.txt" "$SRC/lowram/domain-blocklist.txt"
cp "$REPO_ROOT/config/policies-lowram.json" "$SRC/lowram/policies-lowram.json"
cp "$REPO_ROOT/flags/lowram.flags" "$SRC/lowram/lowram.flags"
cp "$REPO_ROOT/flags/privacy.flags" "$SRC/lowram/privacy.flags"

# Write a chrome://flags style recommendations file
cat > "$SRC/lowram/README.txt" << LR
LowRAM Chromium assets injected $(date -u +%Y-%m-%dT%H:%MZ)
See https://github.com/rehandxtr/lowram-chromium
LR

echo "Done. Log: $LOG"
