#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/env.sh"

"$ROOT/scripts/ungoogled-prepare.sh"

SRC="${LOWRAM_SRC}"
OUT_REL="out/Default"
NINJA_JOBS="${NINJA_JOBS:-2}"

mkdir -p "$SRC/$OUT_REL"
cp "$ROOT/config/args.gn" "$SRC/$OUT_REL/args.gn"

# Fix tool download hostnames after domain substitution (same as portablelinux)
fix_tool_downloading() {
  local s="$SRC"
  sed -i 's/commondatastorage.9oo91eapis.qjz9zk/commondatastorage.googleapis.com/g' \
    "$s/build/linux/sysroot_scripts/sysroots.json" \
    "$s/tools/clang/scripts/update.py" \
    "$s/tools/clang/scripts/build.py" 2>/dev/null || true
  sed -i 's/chromium.9oo91esource.qjz9zk/chromium.googlesource.com/g' \
    "$s/tools/clang/scripts/build.py" \
    "$s/tools/rust/build_rust.py" \
    "$s/tools/rust/build_bindgen.py" 2>/dev/null || true
  sed -i 's/chrome-infra-packages.8pp2p8t.qjz9zk/chrome-infra-packages.appspot.com/g' \
    "$s/tools/rust/build_rust.py" 2>/dev/null || true
}
fix_tool_downloading

cd "$SRC"
echo "==> Updating clang/rust toolchains..."
./tools/rust/update_rust.py
./tools/clang/scripts/update.py
if grep -q 'use_sysroot=true' "$OUT_REL/args.gn"; then
  ./build/linux/sysroot_scripts/install-sysroot.py --arch=amd64 || \
  ./build/linux/sysroot_scripts/install-sysroot.py --arch=x64 || true
fi

if command -v node >/dev/null; then
  mkdir -p third_party/node/linux/node-linux-x64/bin
  ln -sfn "$(command -v node)" third_party/node/linux/node-linux-x64/bin/node
fi

echo "==> Bootstrap GN..."
./tools/gn/bootstrap/bootstrap.py -o "$OUT_REL/gn" --skip-generate-buildfiles
./"$OUT_REL/gn" gen "$OUT_REL" --fail-on-unused-args

echo "==> Ninja chrome -j$NINJA_JOBS (hours)..."
ninja -C "$OUT_REL" -j"$NINJA_JOBS" chrome chromedriver
echo "Binary: $SRC/$OUT_REL/chrome"
