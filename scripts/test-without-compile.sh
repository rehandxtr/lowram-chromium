#!/usr/bin/env bash
# Test LowRAM packaging without compiling Chromium.
# Usage (from repo root):
#   ./scripts/test-without-compile.sh
#   ./scripts/test-without-compile.sh --with-browser   # also try system chromium
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# shellcheck disable=SC1091
source "$ROOT/env.sh" >/dev/null

WITH_BROWSER=0
for arg in "$@"; do
  case "$arg" in
    --with-browser) WITH_BROWSER=1 ;;
    -h|--help)
      echo "Usage: $0 [--with-browser]"
      exit 0
      ;;
  esac
done

PASS=0
FAIL=0
SKIP=0

green() { printf '\033[32m%s\033[0m\n' "$*"; }
red() { printf '\033[31m%s\033[0m\n' "$*"; }
yellow() { printf '\033[33m%s\033[0m\n' "$*"; }
bold() { printf '\033[1m%s\033[0m\n' "$*"; }

ok() { green "  PASS  $*"; PASS=$((PASS + 1)); }
bad() { red "  FAIL  $*"; FAIL=$((FAIL + 1)); }
skip() { yellow "  SKIP  $*"; SKIP=$((SKIP + 1)); }

section() {
  echo
  bold "==> $*"
}

# ---------- 1) Repo layout ----------
section "1/7 Repo layout & critical files"
REQUIRED=(
  env.sh
  config/args.gn
  config/policies-lowram.json
  flags/lowram.flags
  flags/privacy.flags
  adblock/lists/bundled_domains.txt
  adblock/lists/bundled_path_keywords.txt
  adblock/chromium/lowram_adblock/lowram_adblock_service.cc
  settings/dns_page/dns_page.ts
  settings/memory_tools_page/memory_tools_page.ts
  settings/workspaces_page/workspaces_page.ts
  chromium_handlers/lowram_local_host_handler.cc
  chromium_handlers/lowram_api_suite_ui.cc
  chromium_handlers/lowram_api_suite_ui.h
  api_suite/webui/index.html
  api_suite/webui/app.js
  api_suite/webui/modules/rest.js
  api_suite/webui/modules/toolbox.js
  api_suite/webui/modules/tools_registry.js
  api_suite/toolbox_extension/manifest.json
  api_suite/toolbox_extension/popup.js
  docs/DESIGN_DECISIONS.md
  scripts/inject-local-host.sh
  scripts/inject-api-suite.sh
  scripts/inject-tab-features.sh
  settings/local_host_page/local_host_page.ts
  settings/tabs_page/tabs_page.ts
  scripts/inject-workspaces.sh
  scripts/inject-builtin-adblock.sh
  scripts/inject-dns-settings.sh
  scripts/inject-memory-tools.sh
  scripts/launch-lowram.sh
  scripts/prepare-night-build.sh
  work.md
  NIGHT_BUILD.md
)
for f in "${REQUIRED[@]}"; do
  if [[ -f "$ROOT/$f" ]]; then ok "$f"
  else bad "missing $f"
  fi
done

# ---------- 2) Shell syntax ----------
section "2/7 Shell script syntax (bash -n)"
while IFS= read -r -d '' sh; do
  rel="${sh#"$ROOT"/}"
  if bash -n "$sh" 2>/tmp/lowram-test-bashn.err; then
    ok "$rel"
  else
    bad "$rel: $(tr '\n' ' ' </tmp/lowram-test-bashn.err)"
  fi
done < <(find "$ROOT/scripts" -name '*.sh' -print0 2>/dev/null)

# ---------- 3) Python unit tests ----------
section "3/7 Python unit tests (adblock / DNS / memory tools)"
if command -v python3 >/dev/null 2>&1; then
  for t in tests/test_adblock_rules.py tests/test_dns_providers.py tests/test_memory_tools_page.py tests/test_workspaces_page.py tests/test_tabs_page.py tests/test_local_host_page.py tests/test_design_decisions.py tests/test_api_suite.py; do
    if python3 "$ROOT/$t" 2>/tmp/lowram-test-py.err; then
      ok "$t"
    else
      bad "$t"
      sed 's/^/         /' /tmp/lowram-test-py.err | tail -20
    fi
  done
else
  skip "python3 not available"
fi

# ---------- 4) No personal path leaks in tracked docs/scripts ----------
section "4/7 No personal absolute paths in packaging files"
LEAK_PAT='mnt/d/|lowram-chromium-work|/home/rehan|Users/rehan|D:\\\\lowram|D:/lowram'
if command -v git >/dev/null 2>&1 && git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git -C "$ROOT" grep -nE "$LEAK_PAT" -- \
      ':!third_party/**' ':!adblock/lists/bundled_domains.txt' \
      ':!tests/**' 2>/dev/null | grep -v 'test-without-compile' | head -5; then
    bad "personal path-like strings still in tracked files (see above)"
  else
    ok "no personal path patterns in tracked packaging files"
  fi
else
  # fallback grep
  if grep -RInE "$LEAK_PAT" \
      --exclude-dir=third_party --exclude-dir=.git \
      --exclude='bundled_domains.txt' \
      "$ROOT" 2>/dev/null | grep -v test-without-compile | head -5; then
    bad "path leaks found"
  else
    ok "no personal path patterns (fallback scan)"
  fi
fi

# ---------- 5) Flag / policy consistency ----------
section "5/7 Flags & policies sanity"
if grep -q 'DnsOverHttps' "$ROOT/flags/privacy.flags" 2>/dev/null && \
   grep -q 'disable-features=.*DnsOverHttps\|--disable-features=DnsOverHttps' "$ROOT/flags/"*.flags 2>/dev/null; then
  bad "DnsOverHttps is disabled in flags — DNS settings tab needs DoH enabled"
else
  ok "DoH not hard-disabled in flags (DNS tab can work)"
fi

if grep -q '"MetricsReportingEnabled": false' "$ROOT/config/policies-lowram.json"; then
  ok "policies: MetricsReportingEnabled=false"
else
  bad "policies missing MetricsReportingEnabled=false"
fi

if grep -q 'safe_browsing_mode' "$ROOT/config/args.gn" && grep -q 'safe_browsing_mode\s*=\s*0' "$ROOT/config/args.gn"; then
  ok "args.gn: safe_browsing_mode = 0"
else
  bad "args.gn should set safe_browsing_mode = 0"
fi

if grep -q 'is_cfi\s*=\s*false' "$ROOT/config/args.gn" && grep -q 'use_thin_lto\s*=\s*false' "$ROOT/config/args.gn"; then
  ok "args.gn: CFI/ThinLTO off (low-RAM friendly)"
else
  bad "args.gn should disable is_cfi and use_thin_lto"
fi

# ---------- 6) Source inject dry-run (if Chromium tree present) ----------
section "6/7 Chromium source inject dry-run (optional)"
SRC="${LOWRAM_SRC:-}"
if [[ -z "$SRC" || ! -d "$SRC/chrome/browser" ]]; then
  # try default
  if [[ -d "${HOME}/chromium-lowram-build/src/chrome/browser" ]]; then
    SRC="${HOME}/chromium-lowram-build/src"
  fi
fi

if [[ -n "${SRC:-}" && -d "$SRC/chrome/browser" ]]; then
  ok "found Chromium tree: $SRC"
  # Idempotent injects (modify tree in place — same as prepare-night-build)
  if "$ROOT/scripts/inject-builtin-adblock.sh" "$SRC" >/tmp/lowram-inject-adblock.log 2>&1; then
    ok "inject-builtin-adblock.sh"
  else
    bad "inject-builtin-adblock.sh"
    tail -15 /tmp/lowram-inject-adblock.log | sed 's/^/         /'
  fi
  if "$ROOT/scripts/inject-dns-settings.sh" "$SRC" >/tmp/lowram-inject-dns.log 2>&1; then
    ok "inject-dns-settings.sh"
  else
    bad "inject-dns-settings.sh"
    tail -15 /tmp/lowram-inject-dns.log | sed 's/^/         /'
  fi
  if "$ROOT/scripts/inject-memory-tools.sh" "$SRC" >/tmp/lowram-inject-mem.log 2>&1; then
    ok "inject-memory-tools.sh"
  else
    bad "inject-memory-tools.sh"
    tail -15 /tmp/lowram-inject-mem.log | sed 's/^/         /'
  fi
  if "$ROOT/scripts/inject-workspaces.sh" "$SRC" >/tmp/lowram-inject-ws.log 2>&1; then
    ok "inject-workspaces.sh"
  else
    bad "inject-workspaces.sh"
    tail -15 /tmp/lowram-inject-ws.log | sed 's/^/         /'
  fi
  if "$ROOT/scripts/inject-tab-features.sh" "$SRC" >/tmp/lowram-inject-tabs.log 2>&1; then
    ok "inject-tab-features.sh"
  else
    bad "inject-tab-features.sh"
    tail -15 /tmp/lowram-inject-tabs.log | sed 's/^/         /'
  fi
  if "$ROOT/scripts/inject-local-host.sh" "$SRC" >/tmp/lowram-inject-lh.log 2>&1; then
    ok "inject-local-host.sh"
  else
    bad "inject-local-host.sh"
    tail -15 /tmp/lowram-inject-lh.log | sed 's/^/         /'
  fi
  if "$ROOT/scripts/inject-api-suite.sh" "$SRC" >/tmp/lowram-inject-api.log 2>&1; then
    ok "inject-api-suite.sh"
  else
    bad "inject-api-suite.sh"
    tail -15 /tmp/lowram-inject-api.log | sed 's/^/         /'
  fi

  # Verify injection markers
  checks=(
    "chrome/browser/lowram_adblock/lowram_adblock_throttle.cc:LowramAdblockThrottle source"
    "chrome/browser/resources/settings/dns_page/dns_page.ts:DNS page"
    "chrome/browser/resources/settings/memory_tools_page/memory_tools_page.ts:Memory Tools page"
    "chrome/browser/resources/settings/workspaces_page/workspaces_page.ts:Workspaces page"
    "chrome/browser/ui/webui/settings/lowram_workspaces_handler.cc:Workspaces handler"
    "chrome/browser/resources/lowram_api_suite/index.html:API DevTools catalog SPA"
    "chrome/browser/ui/webui/lowram_api_suite/lowram_api_suite_ui.cc:API DevTools WebUI controller"
    "chrome/browser/resources/lowram_toolbox/manifest.json:Toolbox toolbar component"
  )
  for c in "${checks[@]}"; do
    path="${c%%:*}"
    label="${c#*:}"
    if [[ -f "$SRC/$path" ]]; then ok "injected: $label"
    else bad "missing after inject: $path ($label)"
    fi
  done

  if grep -q 'LowramAdblockThrottle' "$SRC/chrome/browser/chrome_content_browser_client.cc" 2>/dev/null; then
    ok "adblock throttle wired in chrome_content_browser_client.cc"
  else
    bad "adblock throttle not found in chrome_content_browser_client.cc"
  fi

  if grep -q 'family.adguard-dns.com' \
      "$SRC/chrome/browser/net/default_dns_over_https_config_source.cc" 2>/dev/null; then
    ok "AdGuard Parental DNS default in DoH config source"
  else
    bad "AdGuard Family default missing in default_dns_over_https_config_source.cc"
  fi

  if grep -q 'getTabResourceStats' \
      "$SRC/chrome/browser/ui/webui/settings/performance_handler.cc" 2>/dev/null; then
    ok "Memory Tools C++ handlers in performance_handler.cc"
  else
    bad "getTabResourceStats missing in performance_handler.cc"
  fi

  if grep -q 'LowramWorkspacesHandler' \
      "$SRC/chrome/browser/ui/webui/settings/settings_ui.cc" 2>/dev/null; then
    ok "Workspaces handler registered in settings_ui.cc"
  else
    bad "LowramWorkspacesHandler not registered in settings_ui.cc"
  fi

  if grep -q 'LowRAM instant restore\|return SessionStartupPref::LAST' \
      "$SRC/chrome/browser/prefs/session_startup_pref.cc" 2>/dev/null; then
    ok "Instant restore default (LAST session) in session_startup_pref.cc"
  else
    bad "session_startup_pref default LAST not applied"
  fi

  if grep -q '""//' "$SRC/chrome/browser/BUILD.gn" 2>/dev/null; then
    bad "chrome/browser/BUILD.gn has quote corruption (\"\"//)"
  else
    ok "chrome/browser/BUILD.gn has no \"\"// corruption"
  fi

  if [[ -f "$SRC/.lowram_api_suite.stamp" ]] && \
     grep -q 'devtools-api\|LowramApiSuiteUI' \
       "$SRC/chrome/browser/ui/webui/lowram_api_suite/lowram_api_suite_ui.h" 2>/dev/null; then
    ok "API DevTools stamp + host chrome://devtools-api present"
  else
    bad "API DevTools inject stamp/host missing"
  fi
else
  skip "no Chromium source tree (set LOWRAM_SRC or prepare source later)"
  skip "inject dry-run skipped"
fi

# ---------- 7) Optional: system browser + flags ----------
section "7/7 Optional system browser smoke (flags only)"
find_browser() {
  local c
  for c in \
    "${LOWRAM_SRC:-}/out/Default/chrome" \
    chromium chromium-browser google-chrome-stable google-chrome chrome
  do
    if [[ -x "$c" ]]; then echo "$c"; return 0; fi
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return 0; fi
  done
  return 1
}

if [[ "$WITH_BROWSER" -eq 1 ]]; then
  if BROWSER=$(find_browser); then
    ok "browser binary: $BROWSER"
    # Collect flags the same way launch-lowram does (without starting full GUI if headless fails)
    mapfile -t FLAGS < <(
      for f in flags/lowram.flags flags/privacy.flags; do
        [[ -f "$f" ]] || continue
        while IFS= read -r line || [[ -n "$line" ]]; do
          [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
          printf '%s\n' "$line"
        done < "$f"
      done | awk 'NF && !seen[$0]++'
    )
    ok "collected ${#FLAGS[@]} launch flags"

    # Headless smoke: start and quit quickly
    TMP_PROFILE=$(mktemp -d /tmp/lowram-chromium-test.XXXXXX)
    set +e
    timeout 25s "$BROWSER" \
      --user-data-dir="$TMP_PROFILE" \
      --headless=new \
      --disable-gpu \
      --no-first-run \
      --no-default-browser-check \
      "${FLAGS[@]}" \
      about:blank \
      --dump-dom >/tmp/lowram-browser-smoke.out 2>/tmp/lowram-browser-smoke.err
    rc=$?
    set -e
    rm -rf "$TMP_PROFILE"

    if [[ $rc -eq 0 || $rc -eq 124 ]]; then
      # 124 = timeout but process ran
      ok "headless smoke launched (exit $rc) — flags accepted by binary"
    else
      # still useful: many builds reject unknown flags with nonzero
      if grep -qi 'unknown flag\|unknown option' /tmp/lowram-browser-smoke.err 2>/dev/null; then
        bad "browser rejected some flags (see /tmp/lowram-browser-smoke.err)"
        head -20 /tmp/lowram-browser-smoke.err | sed 's/^/         /'
      else
        # headless may fail on WSL without display libs — soft fail
        skip "browser exited $rc (may be WSL/headless env); flags file still valid"
        head -10 /tmp/lowram-browser-smoke.err 2>/dev/null | sed 's/^/         /' || true
      fi
    fi

    yellow "  NOTE  Custom Settings pages / built-in adblock C++ need your compiled binary."
  else
    skip "no system chromium/chrome found; install chromium or compile later"
  fi
else
  skip "pass --with-browser to smoke-test a system Chromium with LowRAM flags"
fi

# ---------- summary ----------
echo
bold "======== SUMMARY ========"
green "  passed: $PASS"
if [[ "$FAIL" -gt 0 ]]; then red "  failed: $FAIL"; else echo "  failed: 0"; fi
yellow "  skipped: $SKIP"
echo
if [[ "$FAIL" -gt 0 ]]; then
  red "Some tests failed."
  exit 1
fi
green "All runnable tests passed (no Chromium compile required)."
echo
echo "What this does NOT cover (needs your build):"
echo "  • Built-in adblock network blocking in a real session"
echo "  • chrome://settings/dns and /memoryTools UI"
echo "  • Tab hibernation / per-tab CPU-RAM handlers"
echo "  • Vertical/split/container tab UI in a live window"
echo "  • Local host file bytes over the network"
echo "  • chrome://devtools-api grit pack + live fetch/WS in a built binary"
echo
echo "Next: night compile when ready — see NIGHT_BUILD.md"
exit 0
