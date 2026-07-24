#!/usr/bin/env bash
# Install Google depot_tools (required to fetch/build Chromium).
set -euo pipefail

DEPOT="${DEPOT_TOOLS:-$HOME/depot_tools}"
if [[ -d "$DEPOT/.git" ]]; then
  echo "depot_tools already at $DEPOT"
  git -C "$DEPOT" pull --ff-only || true
else
  git clone --depth 1 https://chromium.googlesource.com/chromium/tools/depot_tools.git "$DEPOT"
fi

# shellcheck disable=SC2016
if ! grep -q 'depot_tools' "$HOME/.bashrc" 2>/dev/null; then
  echo "export PATH=\"$DEPOT:\$PATH\"" >> "$HOME/.bashrc"
  echo "Appended depot_tools to ~/.bashrc"
fi
export PATH="$DEPOT:$PATH"
echo "OK. Open a new shell or: export PATH=\"$DEPOT:\$PATH\""
