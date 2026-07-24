#!/usr/bin/env bash
# Download Chromium, prune Google binaries, apply ungoogled patches + domain sub,
# then layer LowRAM patches and write GN args.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/env.sh"

UG="${LOWRAM_UG}"
BUILD="${LOWRAM_BUILD}"
SRC="${LOWRAM_SRC}"
OUT="${LOWRAM_OUT}"
CACHE="${BUILD}/download_cache"
UG_PORTABLE="${LOWRAM_UG_PORTABLE}"

mkdir -p "$CACHE" "$BUILD"

echo "==> Chromium version: $(cat "$UG/chromium_version.txt") rev $(cat "$UG/revision.txt")"
echo "==> Build root: $BUILD"
df -h "$BUILD" | tail -1

# Prefer python3
PYTHON="${PYTHON:-python3}"

if [[ ! -f "$SRC/.downloaded.stamp" ]]; then
  echo "==> Downloading Chromium lite tarball (ungoogled downloads.ini)..."
  "$PYTHON" "$UG/utils/downloads.py" retrieve -i "$UG/downloads.ini" -c "$CACHE"
  echo "==> Unpacking..."
  "$PYTHON" "$UG/utils/downloads.py" unpack -i "$UG/downloads.ini" -c "$CACHE" "$SRC"
  touch "$SRC/.downloaded.stamp"
else
  echo "==> Sources already downloaded ($SRC)"
fi

if [[ ! -f "$SRC/.pruned.stamp" ]]; then
  echo "==> Pruning prebuilt Google binaries..."
  "$PYTHON" "$UG/utils/prune_binaries.py" "$SRC" "$UG/pruning.list"
  touch "$SRC/.pruned.stamp"
else
  echo "==> Already pruned"
fi

if [[ ! -f "$SRC/.patched.stamp" ]]; then
  echo "==> Applying ungoogled-chromium patches..."
  EXTRA_PATCHES=()
  if [[ -d "$UG_PORTABLE/patches" ]]; then
    EXTRA_PATCHES+=("$UG_PORTABLE/patches")
  fi
  "$PYTHON" "$UG/utils/patches.py" apply "$SRC" "$UG/patches" "${EXTRA_PATCHES[@]}"
  # LowRAM patch series (intent patches skip if no hunks)
  "$ROOT/scripts/apply-patches.sh" "$SRC" || true
  touch "$SRC/.patched.stamp"
else
  echo "==> Already patched"
fi

if [[ ! -f "$SRC/.domsub.stamp" ]]; then
  echo "==> Domain substitution (de-Google hostnames in source)..."
  "$PYTHON" "$UG/utils/domain_substitution.py" apply \
    -r "$UG/domain_regex.list" \
    -f "$UG/domain_substitution.list" \
    -c "$BUILD/domsubcache.tar.gz" \
    "$SRC"
  touch "$SRC/.domsub.stamp"
else
  echo "==> Domain substitution already applied"
fi

echo "==> Injecting built-in adblock + privacy defaults..."
"$ROOT/scripts/inject-builtin-adblock.sh" "$SRC"
"$ROOT/scripts/inject-dns-settings.sh" "$SRC"
"$ROOT/scripts/inject-memory-tools.sh" "$SRC"
"$ROOT/scripts/inject-workspaces.sh" "$SRC"
"$ROOT/scripts/inject-tab-features.sh" "$SRC"
"$ROOT/scripts/inject-local-host.sh" "$SRC"
"$ROOT/scripts/inject-api-suite.sh" "$SRC"
"$ROOT/scripts/ship-adblock-lists.sh" "$SRC/out/Default" || true

echo "==> Writing GN args to $OUT/args.gn"
mkdir -p "$OUT"
cp "$ROOT/config/args.gn" "$OUT/args.gn"

# Stamp tree with assets
mkdir -p "$SRC/lowram"
cp "$ROOT/config/domain-blocklist.txt" "$SRC/lowram/" 2>/dev/null || true
cp "$ROOT/config/policies-lowram.json" "$SRC/lowram/" 2>/dev/null || true
cp "$ROOT/flags/"*.flags "$SRC/lowram/" 2>/dev/null || true

echo
echo "UNGOOGLED PREPARE COMPLETE"
echo "  Source: $SRC"
echo "  Args:   $OUT/args.gn"
echo "Next:"
echo "  1) Ensure 24G swap:  sudo $ROOT/scripts/setup-swap-24g.sh"
echo "  2) Or wsl --shutdown after .wslconfig change"
echo "  3) Build via Docker (recommended):  $ROOT/scripts/ungoogled-build-docker.sh"
echo "  4) Or native (needs deps):          $ROOT/scripts/ungoogled-build-native.sh"
