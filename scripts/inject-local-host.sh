#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
[[ -d "$SRC/chrome/browser/resources/settings" ]] || { echo "no settings"; exit 1; }

echo "==> Local host inject..."
mkdir -p "$SRC/chrome/browser/resources/settings/local_host_page"
cp -a "$ROOT/settings/local_host_page/." "$SRC/chrome/browser/resources/settings/local_host_page/"
cp -a "$ROOT/chromium_handlers/lowram_local_host_handler.h" \
      "$SRC/chrome/browser/ui/webui/settings/lowram_local_host_handler.h"
cp -a "$ROOT/chromium_handlers/lowram_local_host_handler.cc" \
      "$SRC/chrome/browser/ui/webui/settings/lowram_local_host_handler.cc"

python3 - "$SRC" <<'PY'
import re, sys
from pathlib import Path
src = Path(sys.argv[1])
s = src / "chrome/browser/resources/settings"

def ensure_line(path, needle, insert_after_options):
    t = path.read_text(encoding="utf-8", errors="replace")
    if needle in t:
        return
    for a in insert_after_options:
        if a in t:
            path.write_text(t.replace(a, a + "\n" + needle, 1), encoding="utf-8")
            return
    print("WARN could not insert", needle, "into", path)

ensure_line(s/"BUILD.gn", '    "local_host_page/local_host_page.ts",',
            ['    "tabs_page/tabs_page.ts",', '    "workspaces_page/workspaces_page.ts",', '    "dns_page/dns_page.ts",'])
ensure_line(s/"router.ts", "  LOCAL_HOST: Route;",
            ["  TABS_FEATURES: Route;", "  WORKSPACES: Route;", "  DNS: Route;"])

route = s/"route.ts"
t = route.read_text(encoding="utf-8", errors="replace")
if "r.LOCAL_HOST" not in t:
    for a in (
        "  r.TABS_FEATURES = r.BASIC.createSection(\n      '/tabFeatures', 'tabFeatures', 'Tabs');",
        "  r.WORKSPACES = r.BASIC.createSection(\n      '/workspaces', 'workspaces', 'Workspaces');",
        "  r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');",
    ):
        if a in t:
            t = t.replace(a, a + "\n  r.LOCAL_HOST = r.BASIC.createSection(\n"
                          "      '/localHost', 'localHost', 'Local Host');", 1)
            route.write_text(t, encoding="utf-8")
            break

menu = s/"settings_menu/settings_menu.html"
t = menu.read_text(encoding="utf-8", errors="replace")
if 'href="/localHost"' not in t:
    m = re.search(r'(<a role="menuitem" id="tabFeatures" href="/tabFeatures"[\s\S]*?</a>)', t)
    if not m:
        m = re.search(r'(<a role="menuitem" id="workspaces" href="/workspaces"[\s\S]*?</a>)', t)
    if m:
        extra = '''
        <a role="menuitem" id="localHost" href="/localHost"
            class="cr-nav-menu-item">
          <cr-icon icon="settings:storage"></cr-icon>
          Local Host
          <cr-ripple></cr-ripple>
        </a>'''
        menu.write_text(t[:m.end()] + extra + t[m.end():], encoding="utf-8")

main = s/"settings_main/settings_main.html"
t = main.read_text(encoding="utf-8", errors="replace")
t = re.sub(r'\n\s*<div slot="view" id="localHost">[\s\S]*?</div>\s*\n', "\n", t)
if "settings-local-host-page" not in t:
    view = '''
  <div slot="view" id="localHost">
    <template is="dom-if" if="[[renderPlugin_(
        routes_.LOCAL_HOST, lastRoute_, inSearchMode_)]]">
      <settings-local-host-page></settings-local-host-page>
    </template>
  </div>
'''
    for aid in ("tabFeatures", "workspaces", "dns"):
        if f'id="{aid}"' in t:
            t = t.replace(f'  <div slot="view" id="{aid}">', view + f'\n  <div slot="view" id="{aid}">', 1)
            break
    main.write_text(t, encoding="utf-8")

lazy = s/"lazy_load.ts"
t = lazy.read_text(encoding="utf-8", errors="replace")
if "local_host_page" not in t:
    for a in ("import './tabs_page/tabs_page.js';", "import './workspaces_page/workspaces_page.js';"):
        if a in t:
            t = t.replace(a, a + "\nimport './local_host_page/local_host_page.js';", 1)
            break
    t += "\nexport {SettingsLocalHostPageElement} from './local_host_page/local_host_page.js';\n"
    lazy.write_text(t, encoding="utf-8")

sui = src/"chrome/browser/ui/webui/settings/settings_ui.cc"
t = sui.read_text(encoding="utf-8", errors="replace")
if "LowramLocalHostHandler" not in t:
    if "lowram_tab_features_handler.h" in t:
        t = t.replace('#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"',
                      '#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"\n'
                      '#include "chrome/browser/ui/webui/settings/lowram_local_host_handler.h"')
    else:
        t = t.replace('#include "chrome/browser/ui/webui/settings/settings_ui.h"',
                      '#include "chrome/browser/ui/webui/settings/settings_ui.h"\n'
                      '#include "chrome/browser/ui/webui/settings/lowram_local_host_handler.h"')
    for needle in (
        "std::make_unique<settings::LowramTabFeaturesHandler>(profile));",
        "std::make_unique<settings::LowramWorkspacesHandler>(profile));",
        "std::make_unique<PerformanceHandler>());",
    ):
        if needle in t:
            t = t.replace(needle, needle + "\n  AddSettingsPageUIHandler(\n"
                "      std::make_unique<settings::LowramLocalHostHandler>(profile));", 1)
            break
    sui.write_text(t, encoding="utf-8")

bp = src/"chrome/browser/prefs/browser_prefs.cc"
t = bp.read_text(encoding="utf-8", errors="replace")
if "LowramLocalHostHandler" not in t:
    t = t.replace('#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"',
                  '#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"\n'
                  '#include "chrome/browser/ui/webui/settings/lowram_local_host_handler.h"')
    t = t.replace("settings::LowramTabFeaturesHandler::RegisterProfilePrefs(registry);",
                  "settings::LowramTabFeaturesHandler::RegisterProfilePrefs(registry);\n"
                  "  settings::LowramLocalHostHandler::RegisterProfilePrefs(registry);")
    if "LowramLocalHostHandler::RegisterProfilePrefs" not in t:
        t = t.replace("settings::LowramWorkspacesHandler::RegisterProfilePrefs(registry);",
                      "settings::LowramWorkspacesHandler::RegisterProfilePrefs(registry);\n"
                      "  settings::LowramLocalHostHandler::RegisterProfilePrefs(registry);")
    bp.write_text(t, encoding="utf-8")

uib = src/"chrome/browser/ui/BUILD.gn"
t = uib.read_text(encoding="utf-8", errors="replace")
if "lowram_local_host_handler.cc" not in t:
    t = t.replace('      "webui/settings/performance_handler.cc",',
                  '      "webui/settings/performance_handler.cc",\n'
                  '      "webui/settings/lowram_local_host_handler.cc",\n'
                  '      "webui/settings/lowram_local_host_handler.h",')
    uib.write_text(t, encoding="utf-8")

print("local-host inject complete")
(src/".lowram_local_host.stamp").write_text("")
PY
echo "Done."
