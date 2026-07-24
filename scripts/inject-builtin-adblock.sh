#!/usr/bin/env bash
# Copy built-in adblock into Chromium tree and wire CreateURLLoaderThrottles.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
AD_SRC="$ROOT/adblock/chromium/lowram_adblock"
LISTS="$ROOT/adblock/lists"

if [[ ! -d "$SRC/chrome/browser" ]]; then
  echo "No chrome/browser at $SRC" >&2
  exit 1
fi

echo "==> Installing lowram_adblock sources into $SRC"
rm -rf "$SRC/chrome/browser/lowram_adblock"
mkdir -p "$SRC/chrome/browser/lowram_adblock"
cp -a "$AD_SRC/." "$SRC/chrome/browser/lowram_adblock/"

# Ship lists next to future binary via chrome packaging dir + also build/src/adblock
mkdir -p "$SRC/chrome/browser/lowram_adblock/data"
cp -a "$LISTS/bundled_domains.txt" "$LISTS/bundled_path_keywords.txt" \
  "$SRC/chrome/browser/lowram_adblock/data/"
# Runtime path: DIR_EXE/adblock/ — copy into out after build; also stage here:
mkdir -p "$SRC/out/Default/adblock" 2>/dev/null || true
cp -a "$LISTS/bundled_domains.txt" "$LISTS/bundled_path_keywords.txt" \
  "$SRC/out/Default/adblock/" 2>/dev/null || true
mkdir -p "${LOWRAM_BUILD:-$HOME/chromium-lowram-build}/adblock-ship"
cp -a "$LISTS/." "${LOWRAM_BUILD:-$HOME/chromium-lowram-build}/adblock-ship/"

# Wire BUILD.gn — add source_set dep to browser target if missing
BROWSER_GN="$SRC/chrome/browser/BUILD.gn"
if ! grep -q 'lowram_adblock' "$BROWSER_GN"; then
  # Insert public_deps or deps entry near top of chrome/browser static library
  # Prefer: after first deps = [ in the main target "browser"
  python3 - <<'PY' "$BROWSER_GN"
import sys, re
path = sys.argv[1]
text = open(path, encoding='utf-8', errors='replace').read()
if 'lowram_adblock' in text:
    print('BUILD.gn already wired')
    sys.exit(0)
# Add to the big "browser" target deps — look for chrome_content_browser_client.cc in sources
# and add dep on :lowram_adblock via a group import.
# Simplest reliable approach: inject into deps array that includes //components/prefs
needle = '//components/prefs'
idx = text.find(needle)
if idx == -1:
    # fallback: after first deps = [
    m = re.search(r'^\s*deps = \[', text, re.M)
    if not m:
        print('WARN: could not find deps in BUILD.gn', file=sys.stderr)
        sys.exit(0)
    idx = m.end()
    insert_at = idx
    addition = '\n    "//chrome/browser/lowram_adblock",'
else:
    insert_at = idx
    addition = '"//chrome/browser/lowram_adblock",\n    '
text = text[:insert_at] + addition + text[insert_at:]
# Also ensure the source_set is visible — GN allows //chrome/browser/lowram_adblock
# if that dir has BUILD.gn with source_set; path should be //chrome/browser/lowram_adblock
open(path, 'w', encoding='utf-8').write(text)
print('Wired //chrome/browser/lowram_adblock into chrome/browser/BUILD.gn')
PY
fi

# Wire throttle into chrome_content_browser_client.cc
CC="$SRC/chrome/browser/chrome_content_browser_client.cc"
HH="$SRC/chrome/browser/chrome_content_browser_client.h"

if ! grep -q 'lowram_adblock' "$CC"; then
  # Add include after other includes block — after first #include that mentions throttle if any
  python3 - <<'PY' "$CC"
from pathlib import Path
import sys
path = Path(sys.argv[1])
text = path.read_text(encoding='utf-8', errors='replace')
inc = '#include "chrome/browser/lowram_adblock/lowram_adblock_throttle.h"\n'
if inc in text:
    sys.exit(0)
# Insert after last chrome/browser include in the first 200 lines-ish
lines = text.splitlines(keepends=True)
insert_line = 0
for i, line in enumerate(lines[:400]):
    if line.startswith('#include "chrome/browser/'):
        insert_line = i + 1
lines.insert(insert_line, inc)
text = ''.join(lines)

# Inject throttle push in CreateURLLoaderThrottles after result vector creation
marker = 'std::vector<std::unique_ptr<blink::URLLoaderThrottle>> result;'
# There may be multiple — target CreateURLLoaderThrottles specifically
fn = 'ChromeContentBrowserClient::CreateURLLoaderThrottles('
fn_pos = text.find(fn)
if fn_pos == -1:
    print('WARN: CreateURLLoaderThrottles not found', file=sys.stderr)
    path.write_text(text, encoding='utf-8')
    sys.exit(0)
sub = text[fn_pos:]
mpos = sub.find(marker)
if mpos == -1:
    print('WARN: result vector marker not found', file=sys.stderr)
    path.write_text(text, encoding='utf-8')
    sys.exit(0)
abs_pos = fn_pos + mpos + len(marker)
injection = '''

  // LowRAM: built-in network ad/tracker blocker (not an extension).
  result.push_back(std::make_unique<lowram_adblock::LowramAdblockThrottle>());
'''
text = text[:abs_pos] + injection + text[abs_pos:]

# Neutralize Google URL loader throttle when possible
text2 = text.replace(
    'if (auto google_throttle = CreateGoogleURLLoaderThrottle(',
    'if (false && (auto google_throttle = CreateGoogleURLLoaderThrottle('
)
# Only if we didn't break syntax badly — the false && needs extra paren balance
# Safer: comment via if (false)
if text2 != text and text2.count('(') >= text2.count(')'):
    # Actually false && (auto ... might not compile in C++ (auto in &&)
    # Revert that approach
    text2 = text

path.write_text(text, encoding='utf-8')
print('Wired LowramAdblockThrottle into CreateURLLoaderThrottles')
PY
fi

# Disable Google URL loader throttle factory by patching the function body start
# Find CreateGoogleURLLoaderThrottle definition and early-return null
python3 - <<'PY' "$CC"
from pathlib import Path
import sys, re
path = Path(sys.argv[1])
text = path.read_text(encoding='utf-8', errors='replace')
# Multiple possible signatures — force early nullptr return once
if 'LOWRAM_DISABLE_GOOGLE_URL_LOADER_THROTTLE' in text:
    print('Google throttle already disabled')
    sys.exit(0)
# Pattern: function that returns unique_ptr and named CreateGoogleURLLoaderThrottle
pat = re.compile(
    r'(std::unique_ptr<blink::URLLoaderThrottle>\s*\n?'
    r'ChromeContentBrowserClient::CreateGoogleURLLoaderThrottle\s*\([^;]*?\)\s*\{)',
    re.S)
m = pat.search(text)
if not m:
    # try single-line
    pat2 = re.compile(
        r'(ChromeContentBrowserClient::CreateGoogleURLLoaderThrottle\([^{]*\)\s*\{)')
    m = pat2.search(text)
if m:
    insert = m.group(1) + '\n  // LOWRAM_DISABLE_GOOGLE_URL_LOADER_THROTTLE\n  return nullptr;\n#if 0\n'
    text = text[:m.start()] + insert + text[m.end():]
    # close #if 0 before next function — find matching end is hard; use early return only
    # Actually early return without #if 0 is enough if we insert right after {
    text = path.read_text(encoding='utf-8', errors='replace')
    m = re.search(
        r'(ChromeContentBrowserClient::CreateGoogleURLLoaderThrottle\([^{]*\)\s*\{)',
        text)
    if m:
        text = (text[:m.end()] +
                '\n  // LOWRAM_DISABLE_GOOGLE_URL_LOADER_THROTTLE\n'
                '  return nullptr;\n' +
                text[m.end():])
        path.write_text(text, encoding='utf-8')
        print('Disabled CreateGoogleURLLoaderThrottle')
else:
    print('CreateGoogleURLLoaderThrottle not found (ok if ungoogled removed it)')
PY

# Pref defaults: register adblock prefs + force privacy defaults in browser_prefs
BP="$SRC/chrome/browser/prefs/browser_prefs.cc"
if [[ -f "$BP" ]] && ! grep -q 'lowram_adblock' "$BP"; then
  python3 - <<'PY' "$BP"
from pathlib import Path
import sys
path = Path(sys.argv[1])
text = path.read_text(encoding='utf-8', errors='replace')
inc = '#include "chrome/browser/lowram_adblock/lowram_adblock_prefs.h"\n'
if 'lowram_adblock_prefs.h' not in text:
    lines = text.splitlines(keepends=True)
    insert_line = 0
    for i, line in enumerate(lines[:200]):
        if line.startswith('#include "chrome/browser/'):
            insert_line = i + 1
    lines.insert(insert_line, inc)
    text = ''.join(lines)
# Register in RegisterLocalState
if 'lowram_adblock::prefs::RegisterLocalStatePrefs' not in text:
    # Find RegisterLocalState( and add near other RegisterLocalStatePrefs calls
    key = 'void RegisterLocalState(PrefRegistrySimple* registry)'
    pos = text.find(key)
    if pos != -1:
        brace = text.find('{', pos)
        text = (text[:brace+1] +
                '\n  lowram_adblock::prefs::RegisterLocalStatePrefs(registry);\n' +
                text[brace+1:])
path.write_text(text, encoding='utf-8')
print('Registered lowram adblock prefs')
PY
fi

# Apply privacy default overrides file if present
PRIV="$ROOT/scripts/apply-privacy-defaults.py"
if [[ -f "$PRIV" ]]; then
  python3 "$PRIV" "$SRC"
fi

# Stamp
touch "$SRC/.lowram_adblock.stamp"
echo "==> Built-in adblock injection complete"
echo "    Domains list will ship from: $ROOT/adblock/lists/"
