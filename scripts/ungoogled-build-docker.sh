#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/env.sh"

UGP="${LOWRAM_UG_PORTABLE}"
IMAGE="chromium-builder:trixie-slim"
NINJA_JOBS="${NINJA_JOBS:-2}"
BUILD="${LOWRAM_BUILD}"
SRC="${LOWRAM_SRC}"

if [[ ! -f "${SRC}/.domsub.stamp" ]]; then
  echo "Running ungoogled-prepare first..."
  "$ROOT/scripts/ungoogled-prepare.sh"
fi

# Ensure adblock injected
if [[ ! -f "${SRC}/.lowram_adblock.stamp" ]]; then
  "$ROOT/scripts/inject-builtin-adblock.sh" "$SRC"
fi
"$ROOT/scripts/ship-adblock-lists.sh" "${SRC}/out/Default"

mkdir -p "${SRC}/out/Default" "$BUILD/download_cache"
cp "${ROOT}/config/args.gn" "${SRC}/out/Default/args.gn"
grep -q 'target_cpu' "${SRC}/out/Default/args.gn" || echo 'target_cpu = "x64"' >> "${SRC}/out/Default/args.gn"
grep -q 'v8_target_cpu' "${SRC}/out/Default/args.gn" || echo 'v8_target_cpu = "x64"' >> "${SRC}/out/Default/args.gn"
grep -q 'enable_captive_portal' "${SRC}/out/Default/args.gn" || echo 'enable_captive_portal_detection = false' >> "${SRC}/out/Default/args.gn"

echo "==> Building Docker image ${IMAGE}..."
docker buildx build --load -t "$IMAGE" -f "$UGP/docker/build.Dockerfile" "$UGP/docker"

ENTRY="${BUILD}/docker-entry.sh"
cat > "$ENTRY" << 'INNER'
#!/bin/bash
set -euo pipefail
export NINJA_JOBS="${NINJA_JOBS:-2}"
cd /repo
. /repo/scripts/shared.sh
setup_paths

# Prefer already-prepared tree mounted at /repo/build/src
echo "==> $(date -u) NINJA_JOBS=$NINJA_JOBS"
free -h || true

if [ ! -f "${_src_dir}/.domsub.stamp" ] && [ ! -f "${_src_dir}/.downloaded.stamp" ]; then
  fetch_sources false
  apply_patches
  apply_domsub
fi

mkdir -p "${_out_dir}"
if [ -f /lowram/args.gn ]; then
  cp /lowram/args.gn "${_out_dir}/args.gn"
  grep -q 'target_cpu' "${_out_dir}/args.gn" || echo 'target_cpu = "x64"' >> "${_out_dir}/args.gn"
  grep -q 'v8_target_cpu' "${_out_dir}/args.gn" || echo 'v8_target_cpu = "x64"' >> "${_out_dir}/args.gn"
else
  write_gn_args
fi

# Ensure adblock lists beside output
mkdir -p "${_out_dir}/adblock"
if [ -d /lowram/adblock-lists ]; then
  cp -a /lowram/adblock-lists/. "${_out_dir}/adblock/" || true
fi

fix_tool_downloading || true
setup_toolchain

cd "${_src_dir}"
# Bootstrap gn if needed
if [ ! -x out/Default/gn ]; then
  ./tools/gn/bootstrap/bootstrap.py -o out/Default/gn --skip-generate-buildfiles
fi
# Do NOT use --fail-on-unused-args (args drift across Chromium versions)
./out/Default/gn gen out/Default

echo "==> ninja start $(date -u)"
ninja -C out/Default -j"${NINJA_JOBS}" chrome chromedriver
echo "==> BUILD OK $(date -u)"
ls -lh out/Default/chrome out/Default/chromedriver
ls -lh out/Default/adblock/ | head || true
INNER
chmod +x "$ENTRY"

USER_UG="$(id -u):$(id -g)"
LOG="${BUILD}/compile.log"
echo "==> Docker compile log: $LOG  NINJA_JOBS=$NINJA_JOBS"

# Mount: portablelinux repo, full build root as /repo/build (src + download_cache + out)
docker run --rm \
  -u "$USER_UG" \
  -e "NINJA_JOBS=${NINJA_JOBS}" \
  -v "$UGP:/repo" \
  -v "${BUILD}:/repo/build" \
  -v "${ROOT}/config/args.gn:/lowram/args.gn:ro" \
  -v "${ROOT}/adblock/lists:/lowram/adblock-lists:ro" \
  -v "$ENTRY:/lowram/entry.sh:ro" \
  "$IMAGE" bash /lowram/entry.sh 2>&1 | tee "$LOG"

echo "Binary: ${SRC}/out/Default/chrome"
"$ROOT/scripts/ship-adblock-lists.sh" "${SRC}/out/Default"
