#!/usr/bin/env bash
# Launch any Chromium-based browser with LowRAM + privacy flags.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BROWSER="${1:-}"
shift || true

if [[ -z "$BROWSER" ]]; then
  for c in chromium chromium-browser google-chrome-stable google-chrome chrome; do
    if command -v "$c" >/dev/null 2>&1; then
      BROWSER="$(command -v "$c")"
      break
    fi
  done
fi

if [[ -z "${BROWSER}" || ! -x "$BROWSER" && ! -f "$BROWSER" ]]; then
  echo "Usage: $0 /path/to/chrome [extra args...]" >&2
  echo "No Chromium binary found in PATH." >&2
  exit 1
fi

collect_flags() {
  local f line
  for f in "$ROOT/flags/lowram.flags" "$ROOT/flags/privacy.flags"; do
    [[ -f "$f" ]] || continue
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
      printf '%s\n' "$line"
    done < "$f"
  done
}

mapfile -t FLAGS < <(collect_flags)
USER_DATA="${LOWRAM_USER_DATA:-$HOME/.config/lowram-chromium}"
mkdir -p "$USER_DATA"

echo "Binary:    $BROWSER"
echo "User data: $USER_DATA"
echo "Flags:     ${#FLAGS[@]}"
exec "$BROWSER" --user-data-dir="$USER_DATA" "${FLAGS[@]}" "$@"
