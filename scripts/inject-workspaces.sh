#!/usr/bin/env bash
# Inject Workspaces session manager, instant crash restore, multi-profile helpers.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
PAGE="$ROOT/settings/workspaces_page"

if [[ ! -d "$SRC/chrome/browser/resources/settings" ]]; then
  echo "Chromium settings not found at $SRC" >&2
  exit 1
fi

echo "==> Installing Workspaces page..."
mkdir -p "$SRC/chrome/browser/resources/settings/workspaces_page"
cp -a "$PAGE/." "$SRC/chrome/browser/resources/settings/workspaces_page/"

# Handler sources live under chrome/browser/ui/webui/settings/
HANDLER_DIR="$SRC/chrome/browser/ui/webui/settings"
mkdir -p "$HANDLER_DIR"

# ---- C++ WorkspacesHandler ----
cat > "$HANDLER_DIR/lowram_workspaces_handler.h" << 'EOF'
// Copyright 2026 LowRAM Chromium contributors
#ifndef CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_WORKSPACES_HANDLER_H_
#define CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_WORKSPACES_HANDLER_H_

#include "base/memory/raw_ptr.h"
#include "chrome/browser/ui/webui/settings/settings_page_ui_handler.h"
#include "components/prefs/pref_registry_simple.h"

namespace user_prefs {
class PrefRegistrySyncable;
}
class PrefService;
class Profile;

namespace settings {

// Handles Workspaces session manager + instant restore + profile helpers.
class LowramWorkspacesHandler : public SettingsPageUIHandler {
 public:
  explicit LowramWorkspacesHandler(Profile* profile);
  LowramWorkspacesHandler(const LowramWorkspacesHandler&) = delete;
  LowramWorkspacesHandler& operator=(const LowramWorkspacesHandler&) = delete;
  ~LowramWorkspacesHandler() override;

  void RegisterMessages() override;
  void OnJavascriptAllowed() override {}
  void OnJavascriptDisallowed() override {}

  static void RegisterProfilePrefs(user_prefs::PrefRegistrySyncable* registry);

 private:
  void EnsureDefaultWorkspaces();
  base::Value::List GetWorkspacesList();
  base::Value::Dict* FindWorkspace(const std::string& id);
  void PersistWorkspaces(base::Value::List list);
  std::vector<std::string> CollectOpenTabUrls();

  void HandleGetWorkspaces(const base::ListValue& args);
  void HandleSaveWorkspaceFromTabs(const base::ListValue& args);
  void HandleRestoreWorkspace(const base::ListValue& args);
  void HandleActivateWorkspace(const base::ListValue& args);
  void HandleCreateWorkspace(const base::ListValue& args);
  void HandleGetProfiles(const base::ListValue& args);
  void HandleOpenProfilePicker(const base::ListValue& args);
  void HandleSetInstantRestore(const base::ListValue& args);

  raw_ptr<Profile> profile_;
};

}  // namespace settings

#endif  // CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_WORKSPACES_HANDLER_H_
EOF

cat > "$HANDLER_DIR/lowram_workspaces_handler.cc" << 'EOF'
// Copyright 2026 LowRAM Chromium contributors
#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"

#include "base/strings/string_number_conversions.h"
#include "base/strings/utf_string_conversions.h"
#include "base/uuid.h"
#include "base/values.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_attributes_entry.h"
#include "chrome/browser/profiles/profile_attributes_storage.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface_iterator.h"
#include "chrome/browser/ui/browser_window/public/global_browser_collection.h"
#include "chrome/browser/ui/profiles/profile_picker.h"
#include "chrome/browser/ui/tabs/tab_strip_model.h"
#include "chrome/common/pref_names.h"
#include "components/prefs/pref_registry_simple.h"
#include "components/prefs/pref_service.h"
#include "components/prefs/scoped_user_pref_update.h"
#include "components/pref_registry/pref_registry_syncable.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_ui.h"
#include "ui/base/window_open_disposition.h"
#include "url/gurl.h"

namespace settings {
namespace {

constexpr char kWorkspacesPref[] = "lowram.workspaces";
constexpr char kActiveWorkspacePref[] = "lowram.active_workspace_id";
constexpr char kInstantRestorePref[] = "lowram.instant_restore_enabled";

// session.restore_on_startup value for "Continue where you left off"
constexpr int kRestoreLastSession = 1;

base::Value::Dict MakeWorkspace(const std::string& id,
                                const std::string& name,
                                const std::string& space,
                                const std::string& profile_name) {
  base::Value::Dict d;
  d.Set("id", id);
  d.Set("name", name);
  d.Set("space", space);
  d.Set("profileName", profile_name);
  d.Set("urls", base::Value::List());
  return d;
}

}  // namespace

// static
void LowramWorkspacesHandler::RegisterProfilePrefs(
    user_prefs::PrefRegistrySyncable* registry) {
  registry->RegisterListPref(kWorkspacesPref);
  registry->RegisterStringPref(kActiveWorkspacePref, "fe");
  registry->RegisterBooleanPref(kInstantRestorePref, true);
}

LowramWorkspacesHandler::LowramWorkspacesHandler(Profile* profile)
    : profile_(profile) {}

LowramWorkspacesHandler::~LowramWorkspacesHandler() = default;

void LowramWorkspacesHandler::RegisterMessages() {
  web_ui()->RegisterMessageCallback(
      "getWorkspaces",
      base::BindRepeating(&LowramWorkspacesHandler::HandleGetWorkspaces,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "saveWorkspaceFromTabs",
      base::BindRepeating(&LowramWorkspacesHandler::HandleSaveWorkspaceFromTabs,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "restoreWorkspace",
      base::BindRepeating(&LowramWorkspacesHandler::HandleRestoreWorkspace,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "activateWorkspace",
      base::BindRepeating(&LowramWorkspacesHandler::HandleActivateWorkspace,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "createWorkspace",
      base::BindRepeating(&LowramWorkspacesHandler::HandleCreateWorkspace,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "getProfiles",
      base::BindRepeating(&LowramWorkspacesHandler::HandleGetProfiles,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "openProfilePicker",
      base::BindRepeating(&LowramWorkspacesHandler::HandleOpenProfilePicker,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "setInstantRestore",
      base::BindRepeating(&LowramWorkspacesHandler::HandleSetInstantRestore,
                          base::Unretained(this)));
}

void LowramWorkspacesHandler::EnsureDefaultWorkspaces() {
  PrefService* prefs = profile_->GetPrefs();
  const base::Value::List& existing = prefs->GetList(kWorkspacesPref);
  if (!existing.empty()) {
    return;
  }
  base::Value::List list;
  list.Append(MakeWorkspace("fe", "Frontend", "fe", "FE"));
  list.Append(MakeWorkspace("be", "Backend", "be", "BE"));
  list.Append(MakeWorkspace("research", "Research", "research", "Research"));
  prefs->SetList(kWorkspacesPref, std::move(list));
  prefs->SetString(kActiveWorkspacePref, "fe");
}

base::Value::List LowramWorkspacesHandler::GetWorkspacesList() {
  EnsureDefaultWorkspaces();
  return profile_->GetPrefs()->GetList(kWorkspacesPref).Clone();
}

void LowramWorkspacesHandler::PersistWorkspaces(base::Value::List list) {
  profile_->GetPrefs()->SetList(kWorkspacesPref, std::move(list));
}

std::vector<std::string> LowramWorkspacesHandler::CollectOpenTabUrls() {
  std::vector<std::string> urls;
  const Profile* profile = profile_;
  ForEachCurrentBrowserWindowInterfaceOrderedByActivation(
      [profile, &urls](BrowserWindowInterface* browser) {
        if (browser->GetProfile() != profile) {
          return true;
        }
        TabStripModel* model = browser->GetTabStripModel();
        for (int i = 0; i < model->count(); ++i) {
          content::WebContents* wc = model->GetWebContentsAt(i);
          const GURL& url = wc->GetLastCommittedURL();
          if (url.is_valid() && !url.SchemeIs(content::kChromeUIScheme)) {
            urls.push_back(url.spec());
          } else if (url.is_valid()) {
            urls.push_back(url.spec());
          }
        }
        return true;
      });
  return urls;
}

void LowramWorkspacesHandler::HandleGetWorkspaces(const base::ListValue& args) {
  CHECK_EQ(1U, args.size());
  AllowJavascript();
  EnsureDefaultWorkspaces();
  base::DictValue result;
  result.Set("activeId",
             profile_->GetPrefs()->GetString(kActiveWorkspacePref));
  result.Set("workspaces", GetWorkspacesList());
  ResolveJavascriptCallback(args[0], std::move(result));
}

void LowramWorkspacesHandler::HandleSaveWorkspaceFromTabs(
    const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  AllowJavascript();
  const std::string id = args[1].GetString();
  auto urls = CollectOpenTabUrls();
  base::Value::List list = GetWorkspacesList();
  bool found = false;
  for (base::Value& item : list) {
    if (!item.is_dict()) {
      continue;
    }
    base::Value::Dict& d = item.GetDict();
    if (d.FindString("id") && *d.FindString("id") == id) {
      base::Value::List url_list;
      for (const auto& u : urls) {
        url_list.Append(u);
      }
      d.Set("urls", std::move(url_list));
      found = true;
      break;
    }
  }
  if (found) {
    PersistWorkspaces(std::move(list));
  }
  ResolveJavascriptCallback(args[0], base::Value(found));
}

void LowramWorkspacesHandler::HandleRestoreWorkspace(
    const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  AllowJavascript();
  const std::string id = args[1].GetString();
  int opened = 0;

  base::Value::List list = GetWorkspacesList();
  const base::Value::List* url_list = nullptr;
  for (const base::Value& item : list) {
    if (!item.is_dict()) {
      continue;
    }
    const base::Value::Dict& d = item.GetDict();
    if (d.FindString("id") && *d.FindString("id") == id) {
      url_list = d.FindList("urls");
      break;
    }
  }

  BrowserWindowInterface* browser =
      GlobalBrowserCollection::GetInstance()->FindBrowserWithTab(
          web_ui()->GetWebContents());
  if (browser && url_list) {
    for (const base::Value& u : *url_list) {
      if (!u.is_string()) {
        continue;
      }
      GURL gurl(u.GetString());
      if (!gurl.is_valid()) {
        continue;
      }
      browser->OpenGURL(gurl, WindowOpenDisposition::NEW_FOREGROUND_TAB);
      ++opened;
    }
  }
  profile_->GetPrefs()->SetString(kActiveWorkspacePref, id);
  ResolveJavascriptCallback(args[0], base::Value(opened));
}

void LowramWorkspacesHandler::HandleActivateWorkspace(
    const base::ListValue& args) {
  CHECK_EQ(2U, args.size());
  AllowJavascript();
  const std::string id = args[1].GetString();
  profile_->GetPrefs()->SetString(kActiveWorkspacePref, id);
  // Also restore tabs for a true "switch"
  // (frontend may call restore separately)
  ResolveJavascriptCallback(args[0], base::Value(true));
}

void LowramWorkspacesHandler::HandleCreateWorkspace(
    const base::ListValue& args) {
  CHECK_GE(args.size(), 2U);
  AllowJavascript();
  const std::string name = args[1].GetString();
  std::string space = "custom";
  if (args.size() >= 3 && args[2].is_string()) {
    space = args[2].GetString();
  }
  const std::string id = base::Uuid::GenerateRandomV4().AsLowercaseString();
  base::Value::List list = GetWorkspacesList();
  list.Append(MakeWorkspace(id, name, space, name));
  PersistWorkspaces(std::move(list));
  ResolveJavascriptCallback(args[0], base::Value(id));
}

void LowramWorkspacesHandler::HandleGetProfiles(const base::ListValue& args) {
  CHECK_EQ(1U, args.size());
  AllowJavascript();
  base::Value::List out;
  ProfileManager* pm = g_browser_process->profile_manager();
  if (pm) {
    ProfileAttributesStorage& storage = pm->GetProfileAttributesStorage();
    const base::FilePath active_path = profile_->GetPath();
    for (ProfileAttributesEntry* entry :
         storage.GetAllProfilesAttributesSortedForDisplay()) {
      if (!entry) {
        continue;
      }
      base::DictValue d;
      d.Set("name", base::UTF16ToUTF8(entry->GetName()));
      d.Set("path", entry->GetPath().AsUTF8Unsafe());
      d.Set("isActive", entry->GetPath() == active_path);
      out.Append(std::move(d));
    }
  }
  ResolveJavascriptCallback(args[0], std::move(out));
}

void LowramWorkspacesHandler::HandleOpenProfilePicker(
    const base::ListValue& args) {
  AllowJavascript();
  ProfilePicker::Show(ProfilePicker::Params::FromEntryPoint(
      ProfilePicker::EntryPoint::kProfileMenuManageProfiles));
  if (!args.empty()) {
    ResolveJavascriptCallback(args[0], base::Value(true));
  }
}

void LowramWorkspacesHandler::HandleSetInstantRestore(
    const base::ListValue& args) {
  CHECK_GE(args.size(), 2U);
  AllowJavascript();
  const bool enabled = args[1].GetBool();
  PrefService* prefs = profile_->GetPrefs();
  prefs->SetBoolean(kInstantRestorePref, enabled);
  // Continue where you left off vs New Tab
  prefs->SetInteger(prefs::kRestoreOnStartup,
                    enabled ? kRestoreLastSession : 5);
  ResolveJavascriptCallback(args[0], base::Value(true));
}

}  // namespace settings
EOF

python3 - "$SRC" <<'PY'
import re, sys
from pathlib import Path

src = Path(sys.argv[1])
s = src / "chrome/browser/resources/settings"

# BUILD.gn webui
gn = s / "BUILD.gn"
t = gn.read_text(encoding="utf-8", errors="replace")
if "workspaces_page/workspaces_page.ts" not in t:
    for anchor in (
        '"memory_tools_page/memory_tools_page.ts",',
        '"dns_page/dns_page.ts",',
        '"downloads_page/downloads_page.ts",',
    ):
        if anchor in t:
            t = t.replace(anchor, anchor + '\n    "workspaces_page/workspaces_page.ts",', 1)
            break
    gn.write_text(t, encoding="utf-8")
    print("BUILD.gn page")
else:
    print("BUILD.gn page ok")

# router
rt = s / "router.ts"
t = rt.read_text(encoding="utf-8", errors="replace")
if "WORKSPACES: Route" not in t:
    for a in ("  MEMORY_TOOLS: Route;", "  DNS: Route;", "  DOWNLOADS: Route;"):
        if a in t:
            t = t.replace(a, a + "\n  WORKSPACES: Route;", 1)
            break
    rt.write_text(t, encoding="utf-8")
    print("router")
else:
    print("router ok")

# route
route = s / "route.ts"
t = route.read_text(encoding="utf-8", errors="replace")
if "r.WORKSPACES" not in t:
    for a in (
        "  r.MEMORY_TOOLS = r.BASIC.createSection(\n      '/memoryTools', 'memoryTools', 'Memory Tools');",
        "  r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');",
    ):
        if a in t:
            t = t.replace(
                a,
                a + "\n  r.WORKSPACES = r.BASIC.createSection(\n"
                "      '/workspaces', 'workspaces', 'Workspaces');",
                1,
            )
            break
    else:
        if "r.DNS =" in t:
            t = t.replace(
                "r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');",
                "r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');\n"
                "  r.WORKSPACES = r.BASIC.createSection(\n"
                "      '/workspaces', 'workspaces', 'Workspaces');",
                1,
            )
    route.write_text(t, encoding="utf-8")
    print("route")
else:
    print("route ok")

# menu
menu = s / "settings_menu/settings_menu.html"
t = menu.read_text(encoding="utf-8", errors="replace")
if 'href="/workspaces"' not in t:
    m = re.search(
        r'(<a role="menuitem" id="memoryTools" href="/memoryTools"[\s\S]*?</a>)',
        t,
    )
    if not m:
        m = re.search(r'(<a role="menuitem" id="dns" href="/dns"[\s\S]*?</a>)', t)
    if m:
        extra = '''
        <a role="menuitem" id="workspaces" href="/workspaces"
            class="cr-nav-menu-item">
          <cr-icon icon="settings:apps"></cr-icon>
          Workspaces
          <cr-ripple></cr-ripple>
        </a>'''
        t = t[: m.end()] + extra + t[m.end() :]
        menu.write_text(t, encoding="utf-8")
        print("menu")
    else:
        print("WARN menu")
else:
    print("menu ok")

# settings_main
main = s / "settings_main/settings_main.html"
t = main.read_text(encoding="utf-8", errors="replace")
t = re.sub(
    r'\n\s*<div slot="view" id="workspaces">[\s\S]*?</div>\s*\n', "\n", t
)
if "settings-workspaces-page" not in t:
    view = '''
  <div slot="view" id="workspaces">
    <template is="dom-if" if="[[renderPlugin_(
        routes_.WORKSPACES, lastRoute_, inSearchMode_)]]">
      <settings-workspaces-page prefs="{{prefs}}"></settings-workspaces-page>
    </template>
  </div>
'''
    for anchor in ('id="memoryTools"', 'id="dns"', 'pageVisibility_.downloads'):
        if anchor in t:
            if anchor.startswith("id="):
                t = t.replace(
                    f'  <div slot="view" {anchor}>',
                    view + f'\n  <div slot="view" {anchor}>',
                    1,
                )
            else:
                t = t.replace(
                    '  <template is="dom-if" if="[[showPage_(pageVisibility_.downloads)]]">',
                    view + '\n  <template is="dom-if" if="[[showPage_(pageVisibility_.downloads)]]">',
                    1,
                )
            break
    main.write_text(t, encoding="utf-8")
    print("main")
else:
    main.write_text(t, encoding="utf-8")
    print("main ok")

# lazy_load
lazy = s / "lazy_load.ts"
t = lazy.read_text(encoding="utf-8", errors="replace")
if "workspaces_page" not in t:
    for a in (
        "import './memory_tools_page/memory_tools_page.js';",
        "import './dns_page/dns_page.js';",
        "import './downloads_page/downloads_page.js';",
    ):
        if a in t:
            t = t.replace(
                a, a + "\nimport './workspaces_page/workspaces_page.js';", 1
            )
            break
    t += "\nexport {SettingsWorkspacesPageElement} from './workspaces_page/workspaces_page.js';\n"
    lazy.write_text(t, encoding="utf-8")
    print("lazy")
else:
    print("lazy ok")

# settings_ui.cc register handler
sui = src / "chrome/browser/ui/webui/settings/settings_ui.cc"
t = sui.read_text(encoding="utf-8", errors="replace")
if "LowramWorkspacesHandler" not in t:
    if '#include "chrome/browser/ui/webui/settings/performance_handler.h"' in t:
        t = t.replace(
            '#include "chrome/browser/ui/webui/settings/performance_handler.h"',
            '#include "chrome/browser/ui/webui/settings/performance_handler.h"\n'
            '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"',
            1,
        )
    else:
        # after any settings include block
        t = t.replace(
            '#include "chrome/browser/ui/webui/settings/settings_ui.h"',
            '#include "chrome/browser/ui/webui/settings/settings_ui.h"\n'
            '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"',
            1,
        )
    # register after PerformanceHandler
    if "std::make_unique<PerformanceHandler>()" in t:
        t = t.replace(
            "AddSettingsPageUIHandler(std::make_unique<PerformanceHandler>());",
            "AddSettingsPageUIHandler(std::make_unique<PerformanceHandler>());\n"
            "  AddSettingsPageUIHandler(\n"
            "      std::make_unique<settings::LowramWorkspacesHandler>(profile));",
            1,
        )
    else:
        t = t.replace(
            "AddSettingsPageUIHandler(std::make_unique<OnStartupHandler>(profile));",
            "AddSettingsPageUIHandler(std::make_unique<OnStartupHandler>(profile));\n"
            "  AddSettingsPageUIHandler(\n"
            "      std::make_unique<settings::LowramWorkspacesHandler>(profile));",
            1,
        )
    sui.write_text(t, encoding="utf-8")
    print("settings_ui.cc handler")
else:
    print("settings_ui.cc ok")

# BUILD.gn for settings handlers if needed - sources often use wildcards
# Check chrome/browser/ui/webui/settings/BUILD.gn
sbuild = src / "chrome/browser/ui/webui/settings/BUILD.gn"
if sbuild.exists():
    t = sbuild.read_text(encoding="utf-8", errors="replace")
    if "lowram_workspaces_handler" not in t:
        for a in ('"performance_handler.cc",', '"on_startup_handler.cc",'):
            if a in t:
                t = t.replace(
                    a,
                    a
                    + '\n    "lowram_workspaces_handler.cc",\n    "lowram_workspaces_handler.h",',
                    1,
                )
                sbuild.write_text(t, encoding="utf-8")
                print("settings BUILD.gn handler sources")
                break
        else:
            print("WARN: could not add handler to BUILD.gn — may use glob")
    else:
        print("settings BUILD.gn ok")

# Register prefs in browser_prefs.cc
bp = src / "chrome/browser/prefs/browser_prefs.cc"
t = bp.read_text(encoding="utf-8", errors="replace")
if "LowramWorkspacesHandler" not in t:
    if '#include "chrome/browser/ui/webui/settings/performance_handler.h"' in t:
        pass
    # include
    if "lowram_workspaces_handler.h" not in t:
        t = t.replace(
            '#include "chrome/browser/prefs/browser_prefs.h"',
            '#include "chrome/browser/prefs/browser_prefs.h"\n'
            '#include "chrome/browser/ui/webui/settings/lowram_workspaces_handler.h"',
            1,
        )
    # RegisterProfilePrefs call
    if "SessionStartupPref::RegisterProfilePrefs" in t:
        t = t.replace(
            "SessionStartupPref::RegisterProfilePrefs(registry);",
            "SessionStartupPref::RegisterProfilePrefs(registry);\n"
            "  settings::LowramWorkspacesHandler::RegisterProfilePrefs(registry);",
            1,
        )
    bp.write_text(t, encoding="utf-8")
    print("browser_prefs prefs")
else:
    print("browser_prefs ok")

# Instant restore default: SessionStartupPref::GetDefaultStartupType -> LAST
ssp = src / "chrome/browser/prefs/session_startup_pref.cc"
t = ssp.read_text(encoding="utf-8", errors="replace")
if "LowRAM instant restore" not in t:
    old = """SessionStartupPref::Type SessionStartupPref::GetDefaultStartupType() {
#if BUILDFLAG(IS_CHROMEOS)
  return SessionStartupPref::LAST;
#else
#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_LINUX) || BUILDFLAG(IS_MAC)
  if (features::kSetDefaultToContinueSession.Get()) {
    return SessionStartupPref::LAST;
  }
#endif
  return SessionStartupPref::DEFAULT;
#endif
}"""
    new = """SessionStartupPref::Type SessionStartupPref::GetDefaultStartupType() {
  // LowRAM instant restore after crash: always continue last session by default.
  return SessionStartupPref::LAST;
}"""
    if old in t:
        ssp.write_text(t.replace(old, new), encoding="utf-8")
        print("session_startup_pref default LAST")
    else:
        # force simpler replace of DEFAULT return on non-chromeos
        t2 = re.sub(
            r"return SessionStartupPref::DEFAULT;",
            "return SessionStartupPref::LAST;  // LowRAM instant restore",
            t,
            count=1,
        )
        if t2 != t:
            ssp.write_text(t2, encoding="utf-8")
            print("session_startup_pref patched loosely")
        else:
            print("WARN session_startup_pref")
else:
    print("session_startup ok")


# chrome/browser/ui/BUILD.gn lists settings handlers
uibuild = src / "chrome/browser/ui/BUILD.gn"
if uibuild.exists():
    t = uibuild.read_text(encoding="utf-8", errors="replace")
    if "lowram_workspaces_handler" not in t:
        t = t.replace(
            '      "webui/settings/performance_handler.cc",',
            '      "webui/settings/performance_handler.cc",\n'
            '      "webui/settings/lowram_workspaces_handler.cc",\n'
            '      "webui/settings/lowram_workspaces_handler.h",',
            1,
        )
        uibuild.write_text(t, encoding="utf-8")
        print("chrome/browser/ui/BUILD.gn handler sources")
    else:
        print("chrome/browser/ui/BUILD.gn ok")

print("Workspaces inject complete")
PY

touch "$SRC/.lowram_workspaces.stamp"
echo "Done."
