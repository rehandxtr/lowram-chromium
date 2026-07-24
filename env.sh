# LowRAM Chromium environment — source this from the repo root:
#   source ./env.sh
#
# Override any variable before sourcing if you use custom locations.

_LOWRAM_ENV_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"

export LOWRAM_ROOT="${LOWRAM_ROOT:-$_LOWRAM_ENV_DIR}"
export LOWRAM_WORK="${LOWRAM_WORK:-$(dirname "$LOWRAM_ROOT")}"

# Prefer in-repo submodules; fall back to sibling checkouts if present.
if [[ -d "$LOWRAM_ROOT/third_party/ungoogled-chromium" ]]; then
  export LOWRAM_UG="${LOWRAM_UG:-$LOWRAM_ROOT/third_party/ungoogled-chromium}"
else
  export LOWRAM_UG="${LOWRAM_UG:-$LOWRAM_WORK/ungoogled-chromium}"
fi

if [[ -d "$LOWRAM_ROOT/third_party/ungoogled-chromium-portablelinux" ]]; then
  export LOWRAM_UG_PORTABLE="${LOWRAM_UG_PORTABLE:-$LOWRAM_ROOT/third_party/ungoogled-chromium-portablelinux}"
else
  export LOWRAM_UG_PORTABLE="${LOWRAM_UG_PORTABLE:-$LOWRAM_WORK/ungoogled-chromium-portablelinux}"
fi

# Heavy Chromium source/build tree (override with LOWRAM_BUILD if needed)
export LOWRAM_BUILD="${LOWRAM_BUILD:-$HOME/chromium-lowram-build}"
export LOWRAM_SRC="${LOWRAM_SRC:-$LOWRAM_BUILD/src}"
export LOWRAM_OUT="${LOWRAM_OUT:-$LOWRAM_SRC/out/Default}"
export UNGOOGLED_DIR="${UNGOOGLED_DIR:-$LOWRAM_UG}"
export NINJA_JOBS="${NINJA_JOBS:-2}"
export PATH="${DEPOT_TOOLS:-$HOME/depot_tools}:$PATH"

echo "LOWRAM_ROOT=$LOWRAM_ROOT"
echo "LOWRAM_BUILD=$LOWRAM_BUILD (chromium source/build)"
echo "NINJA_JOBS=$NINJA_JOBS"
