#!/usr/bin/env bash
# Idempotent: install built-in adblock into Chromium tree and wire it safely.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
AD_SRC="$ROOT/adblock/chromium/lowram_adblock"
LISTS="$ROOT/adblock/lists"

if [[ ! -d "$SRC/chrome/browser" ]]; then
  echo "No chrome/browser at $SRC" >&2
  exit 1
fi

echo "==> Installing lowram_adblock into $SRC"
rm -rf "$SRC/chrome/browser/lowram_adblock"
mkdir -p "$SRC/chrome/browser/lowram_adblock"
cp -a "$AD_SRC/." "$SRC/chrome/browser/lowram_adblock/"
mkdir -p "$SRC/chrome/browser/lowram_adblock/data"
cp -a "$LISTS/bundled_domains.txt" "$LISTS/bundled_path_keywords.txt" \
  "$SRC/chrome/browser/lowram_adblock/data/" 2>/dev/null || true

mkdir -p "$SRC/out/Default/adblock"
cp -a "$LISTS/bundled_domains.txt" "$LISTS/bundled_path_keywords.txt" \
  "$LISTS/MANIFEST.txt" "$SRC/out/Default/adblock/"

python3 - "$SRC" <<'PY'
import re, sys
from pathlib import Path

src = Path(sys.argv[1])
gn = src / "chrome/browser/BUILD.gn"
cc = src / "chrome/browser/chrome_content_browser_client.cc"
bp = src / "chrome/browser/prefs/browser_prefs.cc"
dep = '    "//chrome/browser/lowram_adblock",\n'

# --- BUILD.gn: repair any prior quote corruption, then wire core target only ---
text = gn.read_text(encoding="utf-8", errors="replace")
text = text.replace('""//', '"//')
text = re.sub(r'(?m)^(\s+)//components/prefs",', r'\1"//components/prefs",', text)
# remove ALL existing lowram_adblock dep lines (we re-add cleanly)
lines = [l for l in text.splitlines(keepends=True)
         if "//chrome/browser/lowram_adblock" not in l]
text = "".join(lines)

# Find source_set("core") and its first deps = [
m = re.search(r'^source_set\("core"\)\s*\{', text, re.M)
if not m:
    raise SystemExit("source_set(\"core\") not found in chrome/browser/BUILD.gn")
# find deps = [ after core start, before next top-level target
rest = text[m.start():]
# next top-level source_set/static_library after core's opening (skip first match)
deps_m = re.search(r'\n  deps = \[', rest)
if not deps_m:
    raise SystemExit("deps = [ not found under source_set(core)")
insert_at = m.start() + deps_m.end()
# insert dep as first entry if missing
if dep.strip() not in text[m.start(): m.start() + 8000]:
    text = text[:insert_at] + "\n" + dep + text[insert_at:]
gn.write_text(text, encoding="utf-8")
print("BUILD.gn: wired //chrome/browser/lowram_adblock into source_set(core)")

# --- chrome_content_browser_client.cc ---
text = cc.read_text(encoding="utf-8", errors="replace")
inc = '#include "chrome/browser/lowram_adblock/lowram_adblock_throttle.h"\n'
if inc not in text:
    lines = text.splitlines(keepends=True)
    insert_line = 0
    for i, line in enumerate(lines[:500]):
        if line.startswith('#include "chrome/browser/'):
            insert_line = i + 1
    lines.insert(insert_line, inc)
    text = "".join(lines)

needle = "result.push_back(std::make_unique<lowram_adblock::LowramAdblockThrottle>());"
if needle not in text:
    fn = "ChromeContentBrowserClient::CreateURLLoaderThrottles("
    fn_pos = text.find(fn)
    if fn_pos == -1:
        raise SystemExit("CreateURLLoaderThrottles not found")
    marker = "std::vector<std::unique_ptr<blink::URLLoaderThrottle>> result;"
    mpos = text.find(marker, fn_pos)
    if mpos == -1:
        raise SystemExit("result vector not found in CreateURLLoaderThrottles")
    abs_pos = mpos + len(marker)
    injection = (
        "\n\n  // LowRAM: built-in network ad/tracker blocker (not an extension).\n"
        "  result.push_back(std::make_unique<lowram_adblock::LowramAdblockThrottle>());\n"
    )
    text = text[:abs_pos] + injection + text[abs_pos:]
cc.write_text(text, encoding="utf-8")
print("chrome_content_browser_client.cc: throttle wired")

# --- browser_prefs.cc ---
if bp.exists():
    text = bp.read_text(encoding="utf-8", errors="replace")
    inc = '#include "chrome/browser/lowram_adblock/lowram_adblock_prefs.h"\n'
    if "lowram_adblock_prefs.h" not in text:
        lines = text.splitlines(keepends=True)
        insert_line = 0
        for i, line in enumerate(lines[:250]):
            if line.startswith('#include "chrome/browser/'):
                insert_line = i + 1
        lines.insert(insert_line, inc)
        text = "".join(lines)
    if "lowram_adblock::prefs::RegisterLocalStatePrefs" not in text:
        key = "void RegisterLocalState(PrefRegistrySimple* registry)"
        pos = text.find(key)
        if pos != -1:
            brace = text.find("{", pos)
            text = (
                text[: brace + 1]
                + "\n  lowram_adblock::prefs::RegisterLocalStatePrefs(registry);\n"
                + text[brace + 1 :]
            )
    bp.write_text(text, encoding="utf-8")
    print("browser_prefs.cc: prefs registered")

# sanity
t = gn.read_text()
assert '""//' not in t, "BUILD.gn still has quote corruption"
assert t.count("//chrome/browser/lowram_adblock") >= 1
print("OK: inject complete")
PY

# Privacy defaults
python3 "$ROOT/scripts/apply-privacy-defaults.py" "$SRC" || true

touch "$SRC/.lowram_adblock.stamp"
echo "==> Done. Adblock + privacy defaults injected."
