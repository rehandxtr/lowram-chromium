#!/usr/bin/env bash
# Run this once before overnight compile. Does NOT compile.
# Usage: ./scripts/prepare-night-build.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/env.sh"

echo "============================================"
echo " LowRAM Chromium — night build preparation"
echo "============================================"
echo "ROOT:  $LOWRAM_ROOT"
echo "BUILD: $LOWRAM_BUILD"
echo "SRC:   $LOWRAM_SRC"
echo

# 1) Ensure source is ungoogled-prepared
if [[ ! -f "${LOWRAM_SRC}/.domsub.stamp" ]]; then
  echo "[1/5] Full ungoogled prepare (download/prune/patch/domsub)..."
  "$ROOT/scripts/ungoogled-prepare.sh"
else
  echo "[1/5] Source already ungoogled (.domsub.stamp present)"
fi

# 2) Inject built-in adblock + privacy defaults (idempotent)
echo "[2/6] Injecting built-in adblock + privacy defaults..."
"$ROOT/scripts/inject-builtin-adblock.sh" "${LOWRAM_SRC}"
echo "[2b/6] Injecting DNS settings tab (AdGuard Parental default)..."
"$ROOT/scripts/inject-dns-settings.sh" "${LOWRAM_SRC}"
echo "Injecting Memory Tools (architecture / hibernation / per-tab)..."
"$ROOT/scripts/inject-memory-tools.sh" "${LOWRAM_SRC}"
echo "Injecting Workspaces (session manager / crash restore / profiles)..."
"$ROOT/scripts/inject-workspaces.sh" "${LOWRAM_SRC}"
echo "Injecting tab features (containers/split/vertical)..."
"$ROOT/scripts/inject-tab-features.sh" "${LOWRAM_SRC}"
echo "Injecting local host server..."
"$ROOT/scripts/inject-local-host.sh" "${LOWRAM_SRC}"
echo "Injecting API Suite (chrome://devtools-api)..."
"$ROOT/scripts/inject-api-suite.sh" "${LOWRAM_SRC}"

# 3) Ship filter lists next to out dir
echo "[3/6] Shipping adblock lists..."
"$ROOT/scripts/ship-adblock-lists.sh" "${LOWRAM_SRC}/out/Default"

# 4) Write final GN args
echo "[4/6] Writing GN args..."
mkdir -p "${LOWRAM_SRC}/out/Default"
cp "$ROOT/config/args.gn" "${LOWRAM_SRC}/out/Default/args.gn"
# forced CLI flags file for launch
mkdir -p "${LOWRAM_SRC}/lowram"
cat > "${LOWRAM_SRC}/lowram/forced_command_line_flags.txt" << 'FLAGS'
--disable-breakpad
--disable-crash-reporter
--disable-domain-reliability
--disable-client-side-phishing-detection
--disable-component-update
--disable-default-apps
--disable-sync
--disable-background-networking
--no-pings
--no-first-run
--metrics-recording-only
--disable-metrics-reporting
--fingerprinting-canvas-image-data-noise
--fingerprinting-canvas-measuretext-noise
--fingerprinting-client-rects-noise
--enable-low-end-device-mode
--renderer-process-limit=3
--process-per-site
--disable-features=AutofillServerCommunication,CertificateTransparencyComponentUpdater,OptimizationHints,InterestGroupStorage,Fledge,BrowsingTopics,PrivacySandboxSettings4,TranslateUI,NetworkTimeServiceQuerying,FedCm,IdleDetection,ClientHints,MediaRouter,DialMediaRouteProvider,GlobalMediaControls,WebRtcHideLocalIpsWithMdns,PartitionedCookies,BackForwardCache,HeavyAdIntervention,AcceptCHFrame,TabHoverCardImages
--enable-features=HighEfficiencyModeAvailable,MemorySaverMode,DiscardTabWithHighMemoryUsage,ParallelDownloading
FLAGS

# 5) Sanity checks
echo "[5/6] Sanity checks..."
python3 - <<'PY'
from pathlib import Path
src = Path.home() / "chromium-lowram-build/src"
# allow LOWRAM_SRC
import os
src = Path(os.environ.get("LOWRAM_SRC", src))
checks = {
  "domsub stamp": src / ".domsub.stamp",
  "adblock stamp": src / ".lowram_adblock.stamp",
  "adblock service": src / "chrome/browser/lowram_adblock/lowram_adblock_service.cc",
  "throttle wire": None,
  "args.gn": src / "out/Default/args.gn",
  "domain list": src / "out/Default/adblock/bundled_domains.txt",
  "BUILD.gn dep": src / "chrome/browser/BUILD.gn",
}
ok = True
for name, path in checks.items():
    if name == "throttle wire":
        cc = (src / "chrome/browser/chrome_content_browser_client.cc").read_text(errors="replace")
        good = "LowramAdblockThrottle" in cc
        print(("OK " if good else "FAIL"), name)
        ok &= good
        continue
    if name == "BUILD.gn dep":
        t = path.read_text(errors="replace")
        good = "//chrome/browser/lowram_adblock" in t and '""//' not in t
        print(("OK " if good else "FAIL"), name)
        ok &= good
        continue
    good = path.exists()
    print(("OK " if good else "FAIL"), name, path if not good else "")
    ok &= good
if checks["domain list"].exists():
    n = sum(1 for _ in open(checks["domain list"]))
    print(f"OK domain rules: {n}")
if not ok:
    raise SystemExit(1)
print("\nALL CHECKS PASSED — ready for night compile.")
PY

cat <<'MSG'

============================================
 READY FOR NIGHT COMPILE
============================================

Start when ready (Docker, ~8h on this machine):

  source ./env.sh
  export NINJA_JOBS=2
  nohup ./scripts/ungoogled-build-docker.sh \
    > ${LOWRAM_BUILD}/compile-nohup.log 2>&1 &

  # monitor:
  tail -f ${LOWRAM_BUILD}/compile-nohup.log

Binary (when done):
  ${LOWRAM_SRC}/out/Default/chrome

Launch with privacy + low-RAM flags:
  ./scripts/launch-lowram.sh ${LOWRAM_SRC}/out/Default/chrome

Features included:
  - ungoogled-chromium privacy (patches + domain sub + prune)
  - built-in adblock (~105k hosts, NOT an extension)
  - low-RAM process model + Memory Saver
  - metrics/sync/SB/topics/fledge disabled
  - fingerprinting noise flags
  - Settings: DNS, Memory Tools, Workspaces, Tabs, Local Host
  - API DevTools at chrome://devtools-api (REST/GQL/gRPC-Web/WS/SSE/mocks/HAR)
============================================
MSG
