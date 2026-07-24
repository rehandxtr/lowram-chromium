#!/usr/bin/env bash
# Enable vertical tabs + split view features; inject Tabs Settings page + handler.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
PAGE="$ROOT/settings/tabs_page"

if [[ ! -d "$SRC/chrome/browser/resources/settings" ]]; then
  echo "Chromium settings missing" >&2
  exit 1
fi

echo "==> Installing Tabs features page..."
mkdir -p "$SRC/chrome/browser/resources/settings/tabs_page"
cp -a "$PAGE/." "$SRC/chrome/browser/resources/settings/tabs_page/"

# Handler
cat > "$SRC/chrome/browser/ui/webui/settings/lowram_tab_features_handler.h" << 'EOF'
// Copyright 2026 LowRAM Chromium contributors
#ifndef CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_TAB_FEATURES_HANDLER_H_
#define CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_TAB_FEATURES_HANDLER_H_

#include "base/memory/raw_ptr.h"
#include "chrome/browser/ui/webui/settings/settings_page_ui_handler.h"

class Profile;

namespace user_prefs {
class PrefRegistrySyncable;
}

namespace settings {

class LowramTabFeaturesHandler : public SettingsPageUIHandler {
 public:
  explicit LowramTabFeaturesHandler(Profile* profile);
  ~LowramTabFeaturesHandler() override;
  LowramTabFeaturesHandler(const LowramTabFeaturesHandler&) = delete;
  LowramTabFeaturesHandler& operator=(const LowramTabFeaturesHandler&) = delete;

  void RegisterMessages() override;
  void OnJavascriptAllowed() override {}
  void OnJavascriptDisallowed() override {}

  static void RegisterProfilePrefs(user_prefs::PrefRegistrySyncable* registry);

 private:
  void EnsureDefaultContainers();
  void HandleGetContainers(const base::ListValue& args);
  void HandleCreateContainer(const base::ListValue& args);
  void HandleSetDefaultContainer(const base::ListValue& args);
  void HandleOpenNewTabInContainer(const base::ListValue& args);
  void HandleSplitActiveTab(const base::ListValue& args);
  void HandleExitSplitView(const base::ListValue& args);
  void HandleSetVerticalTabsEnabled(const base::ListValue& args);

  raw_ptr<Profile> profile_;
};

}  // namespace settings

#endif
EOF

cat > "$SRC/chrome/browser/ui/webui/settings/lowram_tab_features_handler.cc" << 'EOF'
// Copyright 2026 LowRAM Chromium contributors
#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"

#include "base/uuid.h"
#include "base/values.h"
#include "chrome/app/chrome_command_ids.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/browser_commands.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/browser_window/public/global_browser_collection.h"
#include "chrome/common/pref_names.h"
#include "components/pref_registry/pref_registry_syncable.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/web_ui.h"

namespace settings {
namespace {
constexpr char kContainersPref[] = "lowram.containers";
constexpr char kDefaultContainerPref[] = "lowram.default_container_id";
constexpr char kContainersEnabledPref[] = "lowram.containers_enabled";
constexpr char kSplitEnabledPref[] = "lowram.split_tabs_enabled";
}  // namespace

// static
void LowramTabFeaturesHandler::RegisterProfilePrefs(
    user_prefs::PrefRegistrySyncable* registry) {
  registry->RegisterListPref(kContainersPref);
  registry->RegisterStringPref(kDefaultContainerPref, "personal");
  registry->RegisterBooleanPref(kContainersEnabledPref, true);
  registry->RegisterBooleanPref(kSplitEnabledPref, true);
}

LowramTabFeaturesHandler::LowramTabFeaturesHandler(Profile* profile)
    : profile_(profile) {}
LowramTabFeaturesHandler::~LowramTabFeaturesHandler() = default;

void LowramTabFeaturesHandler::RegisterMessages() {
  web_ui()->RegisterMessageCallback(
      "getContainers",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleGetContainers,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "createContainer",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleCreateContainer,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "setDefaultContainer",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleSetDefaultContainer,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "openNewTabInContainer",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleOpenNewTabInContainer,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "splitActiveTab",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleSplitActiveTab,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "exitSplitView",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleExitSplitView,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "setVerticalTabsEnabled",
      base::BindRepeating(&LowramTabFeaturesHandler::HandleSetVerticalTabsEnabled,
                          base::Unretained(this)));
}

void LowramTabFeaturesHandler::EnsureDefaultContainers() {
  PrefService* prefs = profile_->GetPrefs();
  if (!prefs->GetList(kContainersPref).empty()) {
    return;
  }
  base::Value::List list;
  auto add = [&](const char* id, const char* name, const char* color) {
    base::Value::Dict d;
    d.Set("id", id);
    d.Set("name", name);
    d.Set("color", color);
    list.Append(std::move(d));
  };
  add("personal", "Personal", "blue");
  add("work", "Work", "orange");
  add("banking", "Banking", "green");
  add("shopping", "Shopping", "pink");
  prefs->SetList(kContainersPref, std::move(list));
  prefs->SetString(kDefaultContainerPref, "personal");
}

void LowramTabFeaturesHandler::HandleGetContainers(const base::ListValue& args) {
  CHECK_EQ(1U, args.size());
  AllowJavascript();
  EnsureDefaultContainers();
  const std::string def =
      profile_->GetPrefs()->GetString(kDefaultContainerPref);
  base::Value::List out;
  for (const base::Value& v : profile_->GetPrefs()->GetList(kContainersPref)) {
    if (!v.is_dict()) continue;
    base::Value::Dict row = v.GetDict().Clone();
    const std::string* id = row.FindString("id");
    row.Set("isDefault", id && *id == def);
    out.Append(std::move(row));
  }
  ResolveJavascriptCallback(args[0], std::move(out));
}

void LowramTabFeaturesHandler::HandleCreateContainer(
    const base::ListValue& args) {
  CHECK_GE(args.size(), 2U);
  AllowJavascript();
  EnsureDefaultContainers();
  const std::string name = args[1].GetString();
  const std::string id = base::Uuid::GenerateRandomV4().AsLowercaseString();
  base::Value::List list = profile_->GetPrefs()->GetList(kContainersPref).Clone();
  base::Value::Dict d;
  d.Set("id", id);
  d.Set("name", name);
  d.Set("color", "grey");
  list.Append(std::move(d));
  profile_->GetPrefs()->SetList(kContainersPref, std::move(list));
  ResolveJavascriptCallback(args[0], base::Value(id));
}

void LowramTabFeaturesHandler::HandleSetDefaultContainer(
    const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  AllowJavascript();
  profile_->GetPrefs()->SetString(kDefaultContainerPref, args[1].GetString());
  ResolveJavascriptCallback(args[0], base::Value(true));
}

void LowramTabFeaturesHandler::HandleOpenNewTabInContainer(
    const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  AllowJavascript();
  // v1: open NTP; container id stored for phase-2 StoragePartition binding.
  const std::string container_id = args[1].GetString();
  profile_->GetPrefs()->SetString(kDefaultContainerPref, container_id);
  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser) {
    chrome::NewTab(browser);
  }
  ResolveJavascriptCallback(args[0], base::Value(true));
}

void LowramTabFeaturesHandler::HandleSplitActiveTab(
    const base::ListValue& args) {
  AllowJavascript();
  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser) {
    // Chromium split-tab command (no-op if unsupported in this build).
    chrome::ExecuteCommand(browser, IDC_SPLIT_TAB);
  }
  if (!args.empty()) {
    ResolveJavascriptCallback(args[0], base::Value(true));
  }
}

void LowramTabFeaturesHandler::HandleExitSplitView(
    const base::ListValue& args) {
  AllowJavascript();
  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser) {
    // Best-effort: toggle split again / close split via command if available.
    chrome::ExecuteCommand(browser, IDC_SPLIT_TAB);
  }
  if (!args.empty()) {
    ResolveJavascriptCallback(args[0], base::Value(true));
  }
}

void LowramTabFeaturesHandler::HandleSetVerticalTabsEnabled(
    const base::ListValue& args) {
  AllowJavascript();
  bool enabled = true;
  if (args.size() >= 2 && args[1].is_bool()) {
    enabled = args[1].GetBool();
  }
  profile_->GetPrefs()->SetBoolean(prefs::kVerticalTabsEnabled, enabled);
  if (!args.empty()) {
    ResolveJavascriptCallback(args[0], base::Value(true));
  }
}

}  // namespace settings
EOF

python3 - "$SRC" <<'PY'
import re, sys
from pathlib import Path
src = Path(sys.argv[1])

def wire_page(route_const, path, title, id_, component, export_name, after_ids):
    s = src / "chrome/browser/resources/settings"
    # BUILD.gn
    gn = s / "BUILD.gn"
    t = gn.read_text(encoding="utf-8", errors="replace")
    entry = f'"{path}/{path.split("/")[-1] if False else path}.ts"'
    # path is like tabs_page
    ts = f'"{path}/{path}.ts",' if not path.endswith("_page") else f'"{path}/{path}.ts",'
    # fix: path param is tabs_page
    ts_line = f'    "{path}/{path}.ts",'
    if f'"{path}/{path}.ts"' not in t:
        for a in ('"workspaces_page/workspaces_page.ts",', '"memory_tools_page/memory_tools_page.ts",', '"dns_page/dns_page.ts",'):
            if a in t:
                t = t.replace(a, a + "\n" + ts_line, 1)
                break
        gn.write_text(t, encoding="utf-8")

# Manual wire for tabs_page
s = src / "chrome/browser/resources/settings"
gn = s / "BUILD.gn"
t = gn.read_text(encoding="utf-8", errors="replace")
if "tabs_page/tabs_page.ts" not in t:
    for a in ('"workspaces_page/workspaces_page.ts",', '"memory_tools_page/memory_tools_page.ts",', '"dns_page/dns_page.ts",'):
        if a in t:
            t = t.replace(a, a + '\n    "tabs_page/tabs_page.ts",', 1)
            break
    gn.write_text(t, encoding="utf-8")
    print("BUILD.gn tabs")

rt = s / "router.ts"
t = rt.read_text(encoding="utf-8", errors="replace")
if "TABS_FEATURES: Route" not in t:
    for a in ("  WORKSPACES: Route;", "  MEMORY_TOOLS: Route;", "  DNS: Route;"):
        if a in t:
            t = t.replace(a, a + "\n  TABS_FEATURES: Route;", 1)
            break
    rt.write_text(t, encoding="utf-8")

route = s / "route.ts"
t = route.read_text(encoding="utf-8", errors="replace")
if "r.TABS_FEATURES" not in t:
    for a in (
        "  r.WORKSPACES = r.BASIC.createSection(\n      '/workspaces', 'workspaces', 'Workspaces');",
        "  r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');",
    ):
        if a in t:
            t = t.replace(a, a + "\n  r.TABS_FEATURES = r.BASIC.createSection(\n"
                          "      '/tabFeatures', 'tabFeatures', 'Tabs');", 1)
            break
    route.write_text(t, encoding="utf-8")

menu = s / "settings_menu/settings_menu.html"
t = menu.read_text(encoding="utf-8", errors="replace")
if 'href="/tabFeatures"' not in t:
    m = re.search(r'(<a role="menuitem" id="workspaces" href="/workspaces"[\s\S]*?</a>)', t)
    if not m:
        m = re.search(r'(<a role="menuitem" id="dns" href="/dns"[\s\S]*?</a>)', t)
    if m:
        extra = '''
        <a role="menuitem" id="tabFeatures" href="/tabFeatures"
            class="cr-nav-menu-item">
          <cr-icon icon="settings:tab"></cr-icon>
          Tabs
          <cr-ripple></cr-ripple>
        </a>'''
        # settings:tab may not exist
        extra = extra.replace("settings:tab", "settings:list")
        t = t[:m.end()] + extra + t[m.end():]
        menu.write_text(t, encoding="utf-8")

main = s / "settings_main/settings_main.html"
t = main.read_text(encoding="utf-8", errors="replace")
t = re.sub(r'\n\s*<div slot="view" id="tabFeatures">[\s\S]*?</div>\s*\n', "\n", t)
if "settings-tabs-page" not in t:
    view = '''
  <div slot="view" id="tabFeatures">
    <template is="dom-if" if="[[renderPlugin_(
        routes_.TABS_FEATURES, lastRoute_, inSearchMode_)]]">
      <settings-tabs-page prefs="{{prefs}}"></settings-tabs-page>
    </template>
  </div>
'''
    if 'id="workspaces"' in t:
        t = t.replace('  <div slot="view" id="workspaces">', view + '\n  <div slot="view" id="workspaces">', 1)
    main.write_text(t, encoding="utf-8")

lazy = s / "lazy_load.ts"
t = lazy.read_text(encoding="utf-8", errors="replace")
if "tabs_page/tabs_page" not in t:
    for a in ("import './workspaces_page/workspaces_page.js';", "import './dns_page/dns_page.js';"):
        if a in t:
            t = t.replace(a, a + "\nimport './tabs_page/tabs_page.js';", 1)
            break
    t += "\nexport {SettingsTabsPageElement} from './tabs_page/tabs_page.js';\n"
    lazy.write_text(t, encoding="utf-8")

# Enable vertical tabs feature by default
feat = src / "chrome/browser/ui/tabs/features.cc"
if feat.exists():
    t = feat.read_text(encoding="utf-8", errors="replace")
    if "LowRAM" not in t:
        t2 = t.replace(
            "BASE_FEATURE(kVerticalTabs, base::FEATURE_DISABLED_BY_DEFAULT);",
            "BASE_FEATURE(kVerticalTabs, base::FEATURE_ENABLED_BY_DEFAULT);  // LowRAM",
        )
        t2 = t2.replace(
            "BASE_FEATURE(kSplitViewHorizontal, base::FEATURE_DISABLED_BY_DEFAULT);",
            "BASE_FEATURE(kSplitViewHorizontal, base::FEATURE_ENABLED_BY_DEFAULT);  // LowRAM",
        )
        if t2 != t:
            feat.write_text(t2, encoding="utf-8")
            print("features.cc vertical+split enabled by default")
        else:
            print("WARN features.cc patterns")
    else:
        print("features already LowRAM")

# settings_ui + browser_prefs + ui BUILD.gn
sui = src / "chrome/browser/ui/webui/settings/settings_ui.cc"
t = sui.read_text(encoding="utf-8", errors="replace")
if "LowramTabFeaturesHandler" not in t:
    t = t.replace(
        '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"',
        '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"\n'
        '#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"',
    )
    if "lowram_tab_features_handler.h" not in t:
        t = t.replace(
            '#include "chrome/browser/ui/webui/settings/settings_ui.h"',
            '#include "chrome/browser/ui/webui/settings/settings_ui.h"\n'
            '#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"',
        )
    t = t.replace(
        "std::make_unique<settings::LowramWorkspacesHandler>(profile));",
        "std::make_unique<settings::LowramWorkspacesHandler>(profile));\n"
        "  AddSettingsPageUIHandler(\n"
        "      std::make_unique<settings::LowramTabFeaturesHandler>(profile));",
    )
    sui.write_text(t, encoding="utf-8")
    print("settings_ui tab handler")

bp = src / "chrome/browser/prefs/browser_prefs.cc"
t = bp.read_text(encoding="utf-8", errors="replace")
if "LowramTabFeaturesHandler" not in t:
    t = t.replace(
        '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"',
        '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"\n'
        '#include "chrome/browser/ui/webui/settings/lowram_tab_features_handler.h"',
    )
    t = t.replace(
        "settings::LowramWorkspacesHandler::RegisterProfilePrefs(registry);",
        "settings::LowramWorkspacesHandler::RegisterProfilePrefs(registry);\n"
        "  settings::LowramTabFeaturesHandler::RegisterProfilePrefs(registry);",
    )
    bp.write_text(t, encoding="utf-8")

uib = src / "chrome/browser/ui/BUILD.gn"
t = uib.read_text(encoding="utf-8", errors="replace")
if "lowram_tab_features_handler" not in t:
    t = t.replace(
        '      "webui/settings/lowram_workspaces_handler.cc",\n'
        '      "webui/settings/lowram_workspaces_handler.h",',
        '      "webui/settings/lowram_workspaces_handler.cc",\n'
        '      "webui/settings/lowram_workspaces_handler.h",\n'
        '      "webui/settings/lowram_tab_features_handler.cc",\n'
        '      "webui/settings/lowram_tab_features_handler.h",',
    )
    if "lowram_tab_features_handler" not in t:
        t = t.replace(
            '      "webui/settings/performance_handler.cc",',
            '      "webui/settings/performance_handler.cc",\n'
            '      "webui/settings/lowram_tab_features_handler.cc",\n'
            '      "webui/settings/lowram_tab_features_handler.h",',
        )
    uib.write_text(t, encoding="utf-8")
    print("ui BUILD.gn tab handler")

print("tab features inject complete")
PY

touch "$SRC/.lowram_tab_features.stamp"
echo "tab features done"
