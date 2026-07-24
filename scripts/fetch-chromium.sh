#!/usr/bin/env bash
# Fetch Chromium source. Prefer GitHub fork rehandxtr/chromium for git history
# browsing; actual builds usually use googlesource + gclient for DEPS.
set -euo pipefail

export PATH="${DEPOT_TOOLS:-$HOME/depot_tools}:$PATH"
ROOT_SRC="${LOWRAM_SRC:-$HOME/chromium-src}"
FORK_URL="${LOWRAM_FORK_URL:-https://github.com/rehandxtr/chromium.git}"

mkdir -p "$ROOT_SRC"
cd "$ROOT_SRC"

if [[ ! -f .gclient ]]; then
  cat > .gclient << GCLIENT
solutions = [
  {
    "name": "src",
    "url": "https://chromium.googlesource.com/chromium/src.git",
    "managed": False,
    "custom_deps": {},
    "custom_vars": {},
  },
]
GCLIENT
fi

if [[ ! -d src/.git ]]; then
  echo "Fetching Chromium (this downloads tens of GB)..."
  fetch --nohooks chromium
else
  echo "src/ already present"
fi

# Add GitHub fork as a remote for patch review / push workflows
if [[ -d src/.git ]]; then
  git -C src remote remove lowram-fork 2>/dev/null || true
  git -C src remote add lowram-fork "$FORK_URL" || true
  echo "Remote lowram-fork -> $FORK_URL"
fi

echo "Source tree: $ROOT_SRC/src"
echo "Next: ./scripts/sync-and-patch.sh <chromium-tag>"
