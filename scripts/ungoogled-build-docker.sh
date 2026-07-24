#!/usr/bin/env bash
# Build using ungoogled-chromium-portablelinux Docker image.
# Bind-mounts the Linux build directory (fast) + applies LowRAM args after prepare.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/env.sh"

UGP="${LOWRAM_UG_PORTABLE}"
IMAGE="chromium-builder:trixie-slim"

# Ensure ungoogled prepare has run on LOWRAM_BUILD
if [[ ! -f "${LOWRAM_SRC}/.domsub.stamp" ]]; then
  echo "Running ungoogled-prepare first..."
  "$ROOT/scripts/ungoogled-prepare.sh"
fi

echo "==> Building Docker image $IMAGE (Debian build env with deps)..."
docker buildx build --load -t "$IMAGE" -f "$UGP/docker/build.Dockerfile" "$UGP/docker"

# Inject our prepared tree into portablelinux's expected layout via symlink/mount
# portablelinux expects build/ under its root. We point it at LOWRAM_BUILD.
mkdir -p "$UGP/build"
# If UGP/build/src missing, link to our prepared src
if [[ ! -e "$UGP/build/src" ]]; then
  ln -sfn "${LOWRAM_SRC}" "$UGP/build/src"
fi
if [[ ! -e "$UGP/build/download_cache" ]]; then
  ln -sfn "${LOWRAM_BUILD}/download_cache" "$UGP/build/download_cache"
fi

# Overwrite args with LowRAM merged args
mkdir -p "${LOWRAM_SRC}/out/Default"
cp "${LOWRAM_ROOT}/config/args.gn" "${LOWRAM_SRC}/out/Default/args.gn"
# portablelinux write_gn_args overwrites — patch by exporting a stamp so apply skips? 
# Better: run docker with a custom entry that uses our out/LowRAM or patches build.sh

# Custom entry script inside container
ENTRY="$LOWRAM_BUILD/docker-entry.sh"
cat > "$ENTRY" << 'INNER'
#!/bin/bash
set -euo pipefail
export NINJA_JOBS="${NINJA_JOBS:-2}"
cd /repo

# Use shared functions but force our args after write_gn_args
. /repo/scripts/shared.sh
setup_paths

# Sources should already be prepared on host and mounted
if [ ! -f "${_src_dir}/.domsub.stamp" ] && [ ! -f "${_src_dir}/.downloaded.stamp" ]; then
  fetch_sources false
  apply_patches
  apply_domsub
fi

# Always rewrite args with LowRAM file if present
mkdir -p "${_out_dir}"
if [ -f /lowram/args.gn ]; then
  cp /lowram/args.gn "${_out_dir}/args.gn"
  echo "target_cpu = \"x64\"" >> "${_out_dir}/args.gn"
  echo "v8_target_cpu = \"x64\"" >> "${_out_dir}/args.gn"
else
  write_gn_args
fi

fix_tool_downloading || true
setup_toolchain
gn_gen

cd "${_src_dir}"
echo "Ninja -j${NINJA_JOBS}"
ninja -C out/Default -j"${NINJA_JOBS}" chrome chromedriver
INNER
chmod +x "$ENTRY"

USER_UG="$(id -u):$(id -g)"
echo "==> Starting Docker build (this takes many hours; NINJA_JOBS=${NINJA_JOBS:-2})..."
echo "    Memory tip: 24GB swap + NINJA_JOBS=2 on 8GB RAM hosts"

docker run --rm -i \
  -u "$USER_UG" \
  -e "NINJA_JOBS=${NINJA_JOBS:-2}" \
  -v "$UGP:/repo" \
  -v "${LOWRAM_BUILD}:${LOWRAM_BUILD}" \
  -v "${LOWRAM_SRC}:/repo/build/src" \
  -v "${LOWRAM_ROOT}/config/args.gn:/lowram/args.gn:ro" \
  -v "$ENTRY:/lowram/docker-entry.sh:ro" \
  "$IMAGE" bash /lowram/docker-entry.sh

echo "Build finished (if no errors). Binary:"
echo "  ${LOWRAM_SRC}/out/Default/chrome"
