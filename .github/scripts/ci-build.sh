#!/bin/bash
# Host-side orchestrator for LowRAM Chromium CI builds via portablelinux Docker image.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
UGP="${ROOT}/third_party/ungoogled-chromium-portablelinux"

export ARCH="${ARCH:-x86_64}"
PREPARE_ONLY="${_prepare_only:-false}"
FINAL="${_gha_final:-false}"
USE_EXISTING="${_use_existing_image:-false}"
IMAGE="chromium-builder:trixie-slim"
TASK_TIMEOUT="${TASK_TIMEOUT:-18000}"
NINJA_JOBS="${NINJA_JOBS:-2}"

mkdir -p "$ROOT/build" "$ROOT/.github/cache"

if [[ "$USE_EXISTING" == "true" ]]; then
  if [[ ! -f /tmp/chromium-builder.tar ]]; then
    echo "ERROR: /tmp/chromium-builder.tar missing (docker image artifact)"
    exit 1
  fi
  docker load -i /tmp/chromium-builder.tar
else
  docker buildx build --load -t "$IMAGE" -f "$UGP/docker/build.Dockerfile" "$UGP/docker"
fi

USER_UG="$(id -u):$(id -g)"
OUT_FILE="${GITHUB_OUTPUT:-/tmp/gha_output}"
touch "$OUT_FILE"

# Mount portablelinux as /repo, and OUR build dir as /repo/build (overlay).
# Also mount LowRAM args + entry script.
docker run --rm \
  -u "$USER_UG" \
  -e "_prepare_only=${PREPARE_ONLY}" \
  -e "_gha_final=${FINAL}" \
  -e "NINJA_JOBS=${NINJA_JOBS}" \
  -e "TASK_TIMEOUT=${TASK_TIMEOUT}" \
  -e "GITHUB_OUTPUT=/github_output" \
  -v "$UGP:/repo" \
  -v "$ROOT/build:/repo/build" \
  -v "$ROOT/config/args.gn:/lowram/args.gn:ro" \
  -v "$ROOT/.github/scripts/docker-ci-entry.sh:/lowram/entry.sh:ro" \
  -v "$OUT_FILE:/github_output" \
  "$IMAGE" bash /lowram/entry.sh

echo "---- GITHUB_OUTPUT ----"
cat "$OUT_FILE" || true
