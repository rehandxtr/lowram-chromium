#!/usr/bin/env bash
# Rough RSS sample for a running chrome/chromium process tree.
set -euo pipefail
PATTERN="${1:-chrome|chromium}"
echo "Processes matching /$PATTERN/:"
ps -eo pid,rss,comm,args | grep -E "$PATTERN" | grep -v grep || true
echo
echo "Sum RSS (kB) for matching PIDs:"
ps -eo rss,comm,args | grep -E "$PATTERN" | grep -v grep \
  | awk '{s+=$1} END {printf "%d kB (%.1f MB)\n", s, s/1024}'
