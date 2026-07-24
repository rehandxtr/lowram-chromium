#!/usr/bin/env bash
# Inject Settings → Memory Tools (architecture, hibernation, per-tab CPU/RAM).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
PAGE_SRC="$ROOT/settings/memory_tools_page"

if [[ ! -d "$SRC/chrome/browser/resources/settings" ]]; then
  echo "Chromium settings tree not found at $SRC" >&2
  exit 1
fi

echo "==> Installing Memory Tools settings page..."
mkdir -p "$SRC/chrome/browser/resources/settings/memory_tools_page"
cp -a "$PAGE_SRC/." "$SRC/chrome/browser/resources/settings/memory_tools_page/"

python3 - "$SRC" <<'PY'
import re, sys
from pathlib import Path

src = Path(sys.argv[1])
s = src / "chrome/browser/resources/settings"

# BUILD.gn
gn = s / "BUILD.gn"
t = gn.read_text(encoding="utf-8", errors="replace")
if "memory_tools_page/memory_tools_page.ts" not in t:
    t = t.replace(
        '"dns_page/dns_page.ts",',
        '"dns_page/dns_page.ts",\n    "memory_tools_page/memory_tools_page.ts",',
        1,
    )
    if "memory_tools_page/memory_tools_page.ts" not in t:
        t = t.replace(
            '"downloads_page/downloads_page.ts",',
            '"downloads_page/downloads_page.ts",\n    "memory_tools_page/memory_tools_page.ts",',
            1,
        )
    gn.write_text(t, encoding="utf-8")
    print("BUILD.gn: memory_tools_page")
else:
    print("BUILD.gn: ok")

# router.ts
rt = s / "router.ts"
t = rt.read_text(encoding="utf-8", errors="replace")
if "MEMORY_TOOLS: Route" not in t:
    t = t.replace("  DNS: Route;", "  DNS: Route;\n  MEMORY_TOOLS: Route;", 1)
    if "MEMORY_TOOLS: Route" not in t:
        t = t.replace("  DOWNLOADS: Route;", "  DOWNLOADS: Route;\n  MEMORY_TOOLS: Route;", 1)
    rt.write_text(t, encoding="utf-8")
    print("router.ts: MEMORY_TOOLS")
else:
    print("router.ts: ok")

# route.ts
route = s / "route.ts"
t = route.read_text(encoding="utf-8", errors="replace")
if "r.MEMORY_TOOLS" not in t:
    if "r.DNS =" in t:
        t = t.replace(
            "r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');",
            "r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');\n"
            "  r.MEMORY_TOOLS = r.BASIC.createSection(\n"
            "      '/memoryTools', 'memoryTools', 'Memory Tools');",
            1,
        )
    else:
        t = t.replace(
            "r.PRIVACY = r.BASIC.createSection(",
            "r.MEMORY_TOOLS = r.BASIC.createSection(\n"
            "      '/memoryTools', 'memoryTools', 'Memory Tools');\n"
            "  r.PRIVACY = r.BASIC.createSection(",
            1,
        )
    route.write_text(t, encoding="utf-8")
    print("route.ts: MEMORY_TOOLS")
else:
    print("route.ts: ok")

# settings_menu.html
menu = s / "settings_menu/settings_menu.html"
t = menu.read_text(encoding="utf-8", errors="replace")
if 'href="/memoryTools"' not in t:
    m = re.search(r'(<a role="menuitem" id="dns" href="/dns"[\s\S]*?</a>)', t)
    if not m:
        m = re.search(r'(<a role="menuitem" href="/privacy"[\s\S]*?</a>)', t)
    if m:
        extra = '''
        <a role="menuitem" id="memoryTools" href="/memoryTools"
            class="cr-nav-menu-item">
          <cr-icon icon="settings:memory"></cr-icon>
          Memory Tools
          <cr-ripple></cr-ripple>
        </a>'''
        # settings:memory may not exist — use performance icon
        extra = extra.replace("settings:memory", "settings:navigation-performance")
        t = t[: m.end()] + extra + t[m.end() :]
        menu.write_text(t, encoding="utf-8")
        print("menu: Memory Tools")
    else:
        print("WARN: menu anchor not found")
else:
    print("menu: ok")

# settings_main.html
main = s / "settings_main/settings_main.html"
t = main.read_text(encoding="utf-8", errors="replace")
t = re.sub(r'\n\s*<div slot="view" id="memoryTools">[\s\S]*?</div>\s*\n', "\n", t)
if "settings-memory-tools-page" not in t:
    view = '''
  <div slot="view" id="memoryTools">
    <template is="dom-if" if="[[renderPlugin_(
        routes_.MEMORY_TOOLS, lastRoute_, inSearchMode_)]]">
      <settings-memory-tools-page prefs="{{prefs}}"></settings-memory-tools-page>
    </template>
  </div>
'''
    if 'id="dns"' in t:
        t = t.replace(
            '  <div slot="view" id="dns">',
            view + '\n  <div slot="view" id="dns">',
            1,
        )
    else:
        anchor = '  <template is="dom-if" if="[[showPage_(pageVisibility_.downloads)]]">'
        t = t.replace(anchor, view + "\n" + anchor, 1)
    main.write_text(t, encoding="utf-8")
    print("settings_main: Memory Tools view")
else:
    main.write_text(t, encoding="utf-8")
    print("settings_main: ok")

# lazy_load.ts
lazy = s / "lazy_load.ts"
t = lazy.read_text(encoding="utf-8", errors="replace")
if "memory_tools_page" not in t:
    t = t.replace(
        "import './dns_page/dns_page.js';",
        "import './dns_page/dns_page.js';\nimport './memory_tools_page/memory_tools_page.js';",
        1,
    )
    if "memory_tools_page" not in t:
        t = t.replace(
            "import './downloads_page/downloads_page.js';",
            "import './downloads_page/downloads_page.js';\nimport './memory_tools_page/memory_tools_page.js';",
            1,
        )
    t = t.replace(
        "export {SettingsDnsPageElement} from './dns_page/dns_page.js';",
        "export {SettingsDnsPageElement} from './dns_page/dns_page.js';\n"
        "export {SettingsMemoryToolsPageElement} from './memory_tools_page/memory_tools_page.js';",
        1,
    )
    if "SettingsMemoryToolsPageElement" not in t:
        t += "\nexport {SettingsMemoryToolsPageElement} from './memory_tools_page/memory_tools_page.js';\n"
    lazy.write_text(t, encoding="utf-8")
    print("lazy_load: ok")
else:
    print("lazy_load: already")

print("WebUI wiring done")
PY

# --- Patch PerformanceHandler C++ for tab stats / hibernate ---
python3 - "$SRC" <<'PY'
import sys
from pathlib import Path
src = Path(sys.argv[1])
h = src / "chrome/browser/ui/webui/settings/performance_handler.h"
cc = src / "chrome/browser/ui/webui/settings/performance_handler.cc"

if "getTabResourceStats" in cc.read_text(encoding="utf-8", errors="replace"):
    print("PerformanceHandler already patched")
    sys.exit(0)

# Header: add method declarations before closing of class
ht = h.read_text(encoding="utf-8", errors="replace")
if "HandleGetTabResourceStats" not in ht:
    ht = ht.replace(
        "  void HandleGetCpuPerformanceInfo(const base::ListValue& args);\n};",
        """  void HandleGetCpuPerformanceInfo(const base::ListValue& args);

  // LowRAM Memory Tools
  void HandleGetTabResourceStats(const base::ListValue& args);
  void HandleHibernateTab(const base::ListValue& args);
  void HandleHibernateInactiveTabs(const base::ListValue& args);
  void HandleReloadTab(const base::ListValue& args);
  void HandleOpenTaskManager(const base::ListValue& args);
  void HandleOpenDiscardsPage(const base::ListValue& args);

  base::Value BuildTabResourceStats();
  content::WebContents* FindTabById(int id);
};""",
    )
    h.write_text(ht, encoding="utf-8")
    print("performance_handler.h patched")

cct = cc.read_text(encoding="utf-8", errors="replace")

# Includes
includes = """
#include "base/process/process_metrics.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/resource_coordinator/lifecycle_unit_state.mojom.h"
#include "chrome/browser/resource_coordinator/tab_lifecycle_unit_external.h"
#include "chrome/browser/ui/browser_commands.h"
#include "chrome/browser/ui/chrome_pages.h"
#include "chrome/common/webui_url_constants.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/render_process_host.h"
"""
if "tab_lifecycle_unit_external.h" not in cct:
    # after existing includes
    cct = cct.replace(
        '#include "url/gurl.h"',
        '#include "url/gurl.h"' + includes,
        1,
    )

# Register messages
reg = """  web_ui()->RegisterMessageCallback(
      "getCpuPerformanceInfo",
      base::BindRepeating(&PerformanceHandler::HandleGetCpuPerformanceInfo,
                          base::Unretained(this)));
"""
reg_new = reg + """  web_ui()->RegisterMessageCallback(
      "getTabResourceStats",
      base::BindRepeating(&PerformanceHandler::HandleGetTabResourceStats,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "hibernateTab",
      base::BindRepeating(&PerformanceHandler::HandleHibernateTab,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "hibernateInactiveTabs",
      base::BindRepeating(&PerformanceHandler::HandleHibernateInactiveTabs,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "reloadTab",
      base::BindRepeating(&PerformanceHandler::HandleReloadTab,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "openTaskManager",
      base::BindRepeating(&PerformanceHandler::HandleOpenTaskManager,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "openDiscardsPage",
      base::BindRepeating(&PerformanceHandler::HandleOpenDiscardsPage,
                          base::Unretained(this)));
"""
if "getTabResourceStats" not in cct:
    cct = cct.replace(reg, reg_new, 1)

impl = r'''
content::WebContents* PerformanceHandler::FindTabById(int id) {
  int current = 0;
  content::WebContents* found = nullptr;
  const Profile* const profile = Profile::FromWebUI(web_ui());
  ForEachCurrentBrowserWindowInterfaceOrderedByActivation(
      [profile, id, &current, &found](BrowserWindowInterface* browser) {
        if (found || browser->GetProfile() != profile) {
          return true;
        }
        TabStripModel* const tab_strip_model = browser->GetTabStripModel();
        for (int i = 0; i < tab_strip_model->count(); ++i) {
          ++current;
          if (current == id) {
            found = tab_strip_model->GetWebContentsAt(i);
            return false;
          }
        }
        return true;
      });
  return found;
}

base::Value PerformanceHandler::BuildTabResourceStats() {
  base::ListValue tabs;
  const Profile* const profile = Profile::FromWebUI(web_ui());
  int id = 0;

  ForEachCurrentBrowserWindowInterfaceOrderedByActivation(
      [profile, &tabs, &id](BrowserWindowInterface* browser) {
        if (browser->GetProfile() != profile) {
          return true;
        }
        TabStripModel* const tab_strip_model = browser->GetTabStripModel();
        const int active_index = tab_strip_model->active_index();
        for (int i = 0; i < tab_strip_model->count(); ++i) {
          WebContents* const web_contents =
              tab_strip_model->GetWebContentsAt(i);
          ++id;

          base::DictValue row;
          row.Set("id", id);
          row.Set("title", base::UTF16ToUTF8(web_contents->GetTitle()));
          row.Set("url", web_contents->GetLastCommittedURL().spec());
          row.Set("active", i == active_index);

          bool discarded = false;
          auto* lifecycle =
              resource_coordinator::TabLifecycleUnitExternal::FromWebContents(
                  web_contents);
          if (lifecycle) {
            discarded = lifecycle->GetTabState() ==
                        resource_coordinator::mojom::LifecycleUnitState::
                            DISCARDED;
          } else {
            discarded = web_contents->WasDiscarded();
          }
          row.Set("discarded", discarded);

          uint64_t memory_kb = 0;
          double cpu = 0.0;
          if (!discarded) {
            content::RenderFrameHost* rfh =
                web_contents->GetPrimaryMainFrame();
            if (rfh) {
              content::RenderProcessHost* rph = rfh->GetProcess();
              if (rph) {
                memory_kb = rph->GetPrivateMemoryFootprint() / 1024;
                // Process-wide CPU estimate via process metrics when available.
                if (rph->IsReady() && rph->GetProcess().IsValid()) {
                  auto metrics = base::ProcessMetrics::CreateProcessMetrics(
                      rph->GetProcess().Handle());
                  if (metrics) {
                    auto cpu_usage = metrics->GetPlatformIndependentCPUUsage();
                    if (cpu_usage.has_value()) {
                      cpu = cpu_usage.value();
                    }
                  }
                }
              }
            }
          }
          row.Set("memoryKb", static_cast<int>(memory_kb));
          row.Set("cpu", cpu);

          tabs.Append(std::move(row));
        }
        return true;
      });

  return base::Value(std::move(tabs));
}

void PerformanceHandler::HandleGetTabResourceStats(
    const base::ListValue& args) {
  CHECK_EQ(1U, args.size());
  const base::Value& callback_id = args[0];
  AllowJavascript();
  ResolveJavascriptCallback(callback_id, BuildTabResourceStats());
}

void PerformanceHandler::HandleHibernateTab(const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  const base::Value& callback_id = args[0];
  const int id = args[1].GetInt();
  AllowJavascript();

  bool ok = false;
  content::WebContents* contents = FindTabById(id);
  if (contents) {
    auto* lifecycle =
        resource_coordinator::TabLifecycleUnitExternal::FromWebContents(
            contents);
    if (lifecycle) {
      ok = lifecycle->DiscardTab(
          resource_coordinator::mojom::LifecycleUnitDiscardReason::URGENT);
    }
  }
  ResolveJavascriptCallback(callback_id, base::Value(ok));
}

void PerformanceHandler::HandleHibernateInactiveTabs(
    const base::ListValue& args) {
  CHECK_EQ(1U, args.size());
  const base::Value& callback_id = args[0];
  AllowJavascript();

  int hibernated = 0;
  const Profile* const profile = Profile::FromWebUI(web_ui());
  ForEachCurrentBrowserWindowInterfaceOrderedByActivation(
      [profile, &hibernated](BrowserWindowInterface* browser) {
        if (browser->GetProfile() != profile) {
          return true;
        }
        TabStripModel* const tab_strip_model = browser->GetTabStripModel();
        const int active_index = tab_strip_model->active_index();
        for (int i = 0; i < tab_strip_model->count(); ++i) {
          if (i == active_index) {
            continue;
          }
          WebContents* const web_contents =
              tab_strip_model->GetWebContentsAt(i);
          auto* lifecycle =
              resource_coordinator::TabLifecycleUnitExternal::FromWebContents(
                  web_contents);
          if (!lifecycle) {
            continue;
          }
          if (lifecycle->GetTabState() ==
              resource_coordinator::mojom::LifecycleUnitState::DISCARDED) {
            continue;
          }
          if (lifecycle->DiscardTab(
                  resource_coordinator::mojom::LifecycleUnitDiscardReason::
                      URGENT)) {
            ++hibernated;
          }
        }
        return true;
      });

  ResolveJavascriptCallback(callback_id, base::Value(hibernated));
}

void PerformanceHandler::HandleReloadTab(const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  const base::Value& callback_id = args[0];
  const int id = args[1].GetInt();
  AllowJavascript();

  content::WebContents* contents = FindTabById(id);
  if (contents) {
    contents->GetController().SetNeedsReload();
    contents->GetController().LoadIfNecessary();
  }
  ResolveJavascriptCallback(callback_id, base::Value(contents != nullptr));
}

void PerformanceHandler::HandleOpenTaskManager(const base::ListValue& args) {
  AllowJavascript();
  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser) {
    chrome::OpenTaskManager(browser);
  }
}

void PerformanceHandler::HandleOpenDiscardsPage(const base::ListValue& args) {
  AllowJavascript();
  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser) {
    // Open chrome://discards in a new tab if helper available.
    content::OpenURLParams params(
        GURL(chrome::kChromeUIDiscardsURL), content::Referrer(),
        WindowOpenDisposition::NEW_FOREGROUND_TAB,
        ui::PAGE_TRANSITION_LINK, false);
    browser->OpenURL(params, /*navigation_handle_callback=*/{});
  }
}

'''

# Fix OpenURL API - BrowserWindowInterface might differ. Use simpler approach.
impl = impl.replace(
'''void PerformanceHandler::HandleOpenDiscardsPage(const base::ListValue& args) {
  AllowJavascript();
  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser) {
    // Open chrome://discards in a new tab if helper available.
    content::OpenURLParams params(
        GURL(chrome::kChromeUIDiscardsURL), content::Referrer(),
        WindowOpenDisposition::NEW_FOREGROUND_TAB,
        ui::PAGE_TRANSITION_LINK, false);
    browser->OpenURL(params, /*navigation_handle_callback=*/{});
  }
}
''',
'''void PerformanceHandler::HandleOpenDiscardsPage(const base::ListValue& args) {
  AllowJavascript();
  // Frontend opens chrome://discards via window.open; this is a no-op fallback.
}
''')

# Fix OpenTaskManager - check chrome::OpenTaskManager
impl = impl.replace(
'''  if (browser) {
    chrome::OpenTaskManager(browser);
  }
''',
'''  if (browser) {
    chrome::OpenTaskManager(browser);
  }
''')

if "BuildTabResourceStats" not in cct:
    # append before final namespace close
    cct = cct.replace(
        "}  // namespace settings\n",
        impl + "\n}  // namespace settings\n",
        1,
    )
    cc.write_text(cct, encoding="utf-8")
    print("performance_handler.cc patched")
else:
    print("cc already has impl")
PY

# Default Memory Saver aggressive
python3 - "$SRC" <<'PY'
from pathlib import Path
import sys
src = Path(sys.argv[1])
# Find prefs registration for high_efficiency_mode
candidates = list(src.glob("**/user_tuning/prefs.cc"))
for p in candidates:
    t = p.read_text(encoding="utf-8", errors="replace")
    if "high_efficiency_mode.state" in t and "LowRAM" not in t:
        # Try set default after register
        if "SetDefaultPrefValue" in t and "high_efficiency" in t:
            print("prefs already has defaults?", p)
        # Inject comment + defaults at end of RegisterProfilePrefs if present
        if "RegisterProfilePrefs" in t and "LOWRAM_MEMORY_DEFAULTS" not in t:
            # append after function that registers high_efficiency - soft approach:
            # replace RegisterIntegerPref for state default 0 with ENABLED
            import re
            # common pattern: RegisterIntegerPref(k..., 0) for disabled
            t2, n = re.subn(
                r'(RegisterIntegerPref\(\s*kHighEfficiencyModeState[^,]*,\s*)0(\s*\))',
                r'\g<1>1\2  /* LowRAM: Memory Saver ENABLED by default */',
                t,
                count=1,
            )
            t3, n2 = re.subn(
                r'(RegisterIntegerPref\(\s*kHighEfficiencyModeAggressiveness[^,]*,\s*)\d+(\s*\))',
                r'\g<1>2\2  /* LowRAM: AGGRESSIVE */',
                t2,
                count=1,
            )
            if n or n2:
                p.write_text(t3, encoding="utf-8")
                print(f"Default Memory Saver prefs in {p} (n={n},n2={n2})")
            else:
                print(f"Could not patch defaults in {p}")
        break
else:
    print("user_tuning prefs.cc not found for default patch")
PY

touch "$SRC/.lowram_memory_tools.stamp"
echo "==> Memory Tools inject complete"
