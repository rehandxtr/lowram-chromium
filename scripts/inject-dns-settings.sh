#!/usr/bin/env bash
# Inject Settings > DNS tab + default AdGuard Parental Control DoH.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"
DNS_SRC="$ROOT/settings/dns_page"

if [[ ! -d "$SRC/chrome/browser/resources/settings" ]]; then
  echo "Settings resources not found" >&2
  exit 1
fi

echo "==> Installing DNS settings page sources..."
mkdir -p "$SRC/chrome/browser/resources/settings/dns_page"
cp -a "$DNS_SRC/." "$SRC/chrome/browser/resources/settings/dns_page/"

python3 - "$SRC" <<'PY'
import re, sys
from pathlib import Path

src = Path(sys.argv[1])
s = src / "chrome/browser/resources/settings"

# BUILD.gn
gn = s / "BUILD.gn"
t = gn.read_text(encoding="utf-8", errors="replace")
if "dns_page/dns_page.ts" not in t:
    t = t.replace(
        '"downloads_page/downloads_page.ts",',
        '"downloads_page/downloads_page.ts",\n    "dns_page/dns_page.ts",',
        1,
    )
    gn.write_text(t, encoding="utf-8")
    print("BUILD.gn ok")
else:
    print("BUILD.gn already ok")

# router.ts
rt = s / "router.ts"
t = rt.read_text(encoding="utf-8", errors="replace")
if "\n  DNS: Route;" not in t and " DNS: Route;" not in t:
    t = t.replace("  DOWNLOADS: Route;", "  DOWNLOADS: Route;\n  DNS: Route;", 1)
    rt.write_text(t, encoding="utf-8")
    print("router.ts ok")
else:
    print("router.ts already ok")

# route.ts — BASIC section so it shows in main sidebar (near privacy)
route = s / "route.ts"
t = route.read_text(encoding="utf-8", errors="replace")
if "r.DNS =" not in t:
    # After PRIVACY section creation
    m = re.search(
        r"(r\.PRIVACY\s*=\s*r\.BASIC\.createSection\(\s*'/privacy'[^;]*;\s*)",
        t,
    )
    if m:
        t = (
            t[: m.end()]
            + "\n  // LowRAM DNS settings tab (default AdGuard Parental Control)\n"
            + "  r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');\n"
            + t[m.end() :]
        )
        route.write_text(t, encoding="utf-8")
        print("route.ts: DNS under BASIC after privacy")
    else:
        m2 = re.search(
            r"(if \(visibility\.downloads !== false\) \{\s*"
            r"r\.DOWNLOADS\s*=\s*r\.ADVANCED\.createSection\(\s*"
            r"'/downloads'[^;]*;\s*\})",
            t,
            re.S,
        )
        if m2:
            t = (
                t[: m2.start()]
                + "  r.DNS = r.BASIC.createSection('/dns', 'dns', 'DNS');\n\n"
                + m2.group(1)
                + t[m2.end() :]
            )
            route.write_text(t, encoding="utf-8")
            print("route.ts: DNS before downloads")
        else:
            print("WARN: route.ts anchor not found")
else:
    print("route.ts already has DNS")

# settings_menu.html
menu = s / "settings_menu/settings_menu.html"
t = menu.read_text(encoding="utf-8", errors="replace")
if 'href="/dns"' not in t:
    m = re.search(r'(<a role="menuitem" href="/privacy"[\s\S]*?</a>)', t)
    if m:
        extra = '''
        <a role="menuitem" id="dns" href="/dns"
            class="cr-nav-menu-item">
          <cr-icon icon="settings:language"></cr-icon>
          DNS
          <cr-ripple></cr-ripple>
        </a>'''
        t = t[: m.end()] + extra + t[m.end() :]
        menu.write_text(t, encoding="utf-8")
        print("menu: DNS item")
    else:
        print("WARN: privacy menu item not found")
else:
    print("menu already has DNS")

# settings_main.html — mirror downloads plugin pattern
main = s / "settings_main/settings_main.html"
t = main.read_text(encoding="utf-8", errors="replace")
# Remove any previous broken dns block
t = re.sub(r'\n\s*<div slot="view" id="dns">[\s\S]*?</div>\s*\n', "\n", t)
dns_view = '''
  <div slot="view" id="dns">
    <template is="dom-if" if="[[renderPlugin_(
        routes_.DNS, lastRoute_, inSearchMode_)]]">
      <settings-dns-page prefs="{{prefs}}"></settings-dns-page>
    </template>
  </div>
'''
if "settings-dns-page" not in t:
    # insert before downloads template
    anchor = '  <template is="dom-if" if="[[showPage_(pageVisibility_.downloads)]]">'
    if anchor in t:
        t = t.replace(anchor, dns_view + "\n" + anchor, 1)
        main.write_text(t, encoding="utf-8")
        print("settings_main: DNS view")
    else:
        print("WARN: downloads anchor missing")
else:
    main.write_text(t, encoding="utf-8")
    print("settings_main: cleaned/kept DNS")

# lazy_load.ts
lazy = s / "lazy_load.ts"
t = lazy.read_text(encoding="utf-8", errors="replace")
if "dns_page/dns_page" not in t:
    t = t.replace(
        "import './downloads_page/downloads_page.js';",
        "import './downloads_page/downloads_page.js';\nimport './dns_page/dns_page.js';",
        1,
    )
    t = t.replace(
        "export {SettingsDownloadsPageElement} from './downloads_page/downloads_page.js';",
        "export {SettingsDownloadsPageElement} from './downloads_page/downloads_page.js';\n"
        "export {SettingsDnsPageElement} from './dns_page/dns_page.js';",
        1,
    )
    lazy.write_text(t, encoding="utf-8")
    print("lazy_load ok")
else:
    print("lazy_load already ok")

# Default DoH → AdGuard Parental Control (Family)
doh = src / "chrome/browser/net/default_dns_over_https_config_source.cc"
t = doh.read_text(encoding="utf-8", errors="replace")
if "family.adguard-dns.com" not in t:
    old = """  if (set_up_pref_defaults) {
    local_state->SetDefaultPrefValue(prefs::kDnsOverHttpsMode,
                                     base::Value(SecureDnsConfig::ModeToString(
                                         net::SecureDnsMode::kOff)));
  }"""
    new = """  if (set_up_pref_defaults) {
    // LowRAM: default Secure DNS = AdGuard Parental Control (Family).
    // Changeable under chrome://settings/dns
    local_state->SetDefaultPrefValue(
        prefs::kDnsOverHttpsMode,
        base::Value(SecureDnsConfig::ModeToString(net::SecureDnsMode::kSecure)));
    local_state->SetDefaultPrefValue(
        prefs::kDnsOverHttpsTemplates,
        base::Value("https://family.adguard-dns.com/dns-query"));
  }"""
    if old in t:
        doh.write_text(t.replace(old, new), encoding="utf-8")
        print("DoH default: AdGuard Family")
    else:
        # try flexible
        t2, n = re.subn(
            r"net::SecureDnsMode::kOff",
            "net::SecureDnsMode::kSecure",
            t,
            count=1,
        )
        if n and "SetDefaultPrefValue" in t2:
            # inject templates line after first SetDefaultPrefValue for mode
            t2 = t2.replace(
                "net::SecureDnsMode::kSecure)));",
                "net::SecureDnsMode::kSecure)));\n"
                "    local_state->SetDefaultPrefValue(\n"
                "        prefs::kDnsOverHttpsTemplates,\n"
                '        base::Value("https://family.adguard-dns.com/dns-query"));',
                1,
            )
            doh.write_text(t2, encoding="utf-8")
            print("DoH default: patched flexibly")
        else:
            print("WARN: DoH default patch failed")
else:
    print("DoH default already set")

print("DNS inject complete")
PY

touch "$SRC/.lowram_dns_settings.stamp"
echo "Done."
