#!/usr/bin/env bash
# Create a 24GB swapfile on WSL Linux disk (NOT on /mnt/d — swap on 9p is terrible).
set -euo pipefail

SWAPFILE="${SWAPFILE:-/swapfile-lowram}"
SIZE_GB="${SIZE_GB:-24}"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Re-running with sudo..."
  exec sudo bash "$0" "$@"
fi

if swapon --show | grep -q "$SWAPFILE"; then
  echo "Already active: $SWAPFILE"
  swapon --show
  free -h
  exit 0
fi

if [[ ! -f "$SWAPFILE" ]]; then
  echo "Allocating ${SIZE_GB}G at $SWAPFILE ..."
  # fallocate is fast on ext4
  fallocate -l "${SIZE_GB}G" "$SWAPFILE" || dd if=/dev/zero of="$SWAPFILE" bs=1G count="$SIZE_GB" status=progress
  chmod 600 "$SWAPFILE"
  mkswap "$SWAPFILE"
fi

swapon "$SWAPFILE"
echo "Swap enabled."
swapon --show
free -h

# Persist for this WSL session reboots via /etc/fstab if not present
if ! grep -q "$SWAPFILE" /etc/fstab 2>/dev/null; then
  echo "$SWAPFILE none swap sw 0 0" >> /etc/fstab
  echo "Added to /etc/fstab"
fi

echo
echo "Optional: also set Windows-side WSL swap in %UserProfile%\\.wslconfig :"
echo "  [wsl2]"
echo "  swap=24GB"
echo "Then: wsl --shutdown  (from PowerShell) and reopen."
