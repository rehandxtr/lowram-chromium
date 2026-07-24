#!/usr/bin/env bash
# Checkout a Chromium tag/branch, sync DEPS, apply LowRAM patches.
set -euo pipefail

export PATH="${DEPOT_TOOLS:-$HOME/depot_tools}:$PATH"
ROOT_SRC="${LOWRAM_SRC:-$HOME/chromium-src}"
SRC="$ROOT_SRC/src"
TAG="${1:-}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [[ -z "$TAG" ]]; then
  echo "Usage: $0 <chromium-version-tag>" >&2
  echo "Example: $0 131.0.6778.108" >&2
  exit 1
fi

if [[ ! -d "$SRC/.git" ]]; then
  echo "Missing $SRC — run scripts/fetch-chromium.sh first" >&2
  exit 1
fi

cd "$SRC"
git fetch origin "refs/tags/$TAG:refs/tags/$TAG" 2>/dev/null \
  || git fetch origin tag "$TAG" --force
git checkout -f "$TAG"
gclient sync --with_branch_heads --with_tags -D

echo "Applying LowRAM patches..."
"$REPO_ROOT/scripts/apply-patches.sh" "$SRC"

# Optional: import ungoogled-chromium if present
UG="${UNGOOGLED_DIR:-}"
if [[ -n "$UG" && -d "$UG/patches" ]]; then
  echo "Applying ungoogled-chromium patches from $UG"
  # ungoogled uses its own utility; call if available
  if [[ -x "$UG/utils/patches.py" ]] || [[ -f "$UG/utils/patches.py" ]]; then
    python3 "$UG/utils/patches.py" apply "$SRC" "$UG/patches" || {
      echo "WARN: ungoogled patches had failures — review manually" >&2
    }
  fi
fi

echo "Sync + patch complete at tag $TAG"
