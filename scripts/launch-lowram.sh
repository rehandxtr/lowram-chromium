#!/usr/bin/env bash
# Launch LowRAM Chromium with privacy + low-RAM flags. Built-in adblock is in-process.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BROWSER="${1:-}"
shift || true

if [[ -z "$BROWSER" ]]; then
  for c in \
    "${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}/out/Default/chrome" \
    chromium chromium-browser google-chrome-stable google-chrome chrome
  do
    if [[ -x "$c" ]]; then BROWSER="$c"; break; fi
    if command -v "$c" >/dev/null 2>&1; then BROWSER="$(command -v "$c")"; break; fi
  done
fi

if [[ -z "${BROWSER}" || ! -e "$BROWSER" ]]; then
  echo "Usage: $0 /path/to/chrome [extra args...]" >&2
  exit 1
fi

# Ship lists next to binary if missing
BINDIR="$(cd "$(dirname "$BROWSER")" && pwd)"
if [[ ! -f "$BINDIR/adblock/bundled_domains.txt" ]]; then
  "$ROOT/scripts/ship-adblock-lists.sh" "$BINDIR" || true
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
  if [[ -f "$ROOT/../../chromium-lowram-build/src/lowram/forced_command_line_flags.txt" ]]; then
    :
  fi
  if [[ -f "${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}/lowram/forced_command_line_flags.txt" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
      printf '%s\n' "$line"
    done < "${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}/lowram/forced_command_line_flags.txt"
  fi
}

mapfile -t FLAGS < <(collect_flags | awk 'NF && !seen[$0]++')
USER_DATA="${LOWRAM_USER_DATA:-$HOME/.config/lowram-chromium}"
mkdir -p "$USER_DATA"

echo "Binary:    $BROWSER"
echo "User data: $USER_DATA"
echo "Flags:     ${#FLAGS[@]}"
echo "Adblock:   built-in network blocker (lists in $BINDIR/adblock/)"
exec "$BROWSER" --user-data-dir="$USER_DATA" "${FLAGS[@]}" "$@"
