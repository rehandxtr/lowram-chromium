#!/bin/bash
set -euo pipefail
# Inside chromium-builder container
cd /repo
. /repo/scripts/shared.sh
setup_paths

NINJA_JOBS="${NINJA_JOBS:-2}"
TASK_TIMEOUT="${TASK_TIMEOUT:-18000}"
PREPARE_ONLY="${_prepare_only:-false}"
FINAL="${_gha_final:-false}"
GOUT="${GITHUB_OUTPUT:-/github_output}"

write_status() {
  echo "status=$1" | tee -a "$GOUT" || echo "status=$1"
}

apply_lowram_args() {
  mkdir -p "${_out_dir}"
  if [ -f /lowram/args.gn ]; then
    cp /lowram/args.gn "${_out_dir}/args.gn"
    grep -q 'target_cpu' "${_out_dir}/args.gn" || echo 'target_cpu = "x64"' >> "${_out_dir}/args.gn"
    grep -q 'v8_target_cpu' "${_out_dir}/args.gn" || echo 'v8_target_cpu = "x64"' >> "${_out_dir}/args.gn"
  else
    write_gn_args
  fi
}

if [ "$PREPARE_ONLY" = "true" ]; then
  fetch_sources false
  apply_patches
  apply_domsub
  apply_lowram_args
  fix_tool_downloading || true
  setup_toolchain
  gn_gen
  write_status completed
  exit 0
fi

# Ensure args stick across chunks
apply_lowram_args

# If gn not ready (shouldn't happen mid-chain), bootstrap
if [ ! -x "${_out_dir}/gn" ]; then
  fix_tool_downloading || true
  setup_toolchain
  gn_gen
fi

cd "${_src_dir}"
set +e
timeout -k 5m -s INT "${TASK_TIMEOUT}s" ninja -C out/Default -j"${NINJA_JOBS}" chrome chromedriver
rc=$?
set -e

if [ "$FINAL" != "true" ] && [ "$rc" -eq 124 ]; then
  echo "Chunk timed out after ${TASK_TIMEOUT}s — will resume in next job"
  write_status running
  exit 0
fi

if [ "$rc" -eq 0 ] && [ -x "${_out_dir}/chrome" ]; then
  write_status completed
  ls -lh "${_out_dir}/chrome" "${_out_dir}/chromedriver" || true
  exit 0
fi

write_status failed
exit "$rc"
