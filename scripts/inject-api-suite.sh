#!/usr/bin/env bash
# Inject native API Development Suite (Postman-like) at chrome://devtools-api.
# Idempotent. Pure SPA (fetch/WS/SSE/localStorage) + thin WebUI controller.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-${LOWRAM_SRC:-$HOME/chromium-lowram-build/src}}"

if [[ ! -d "$SRC/chrome/browser" ]]; then
  echo "no chrome/browser under $SRC — skip devtools-api inject (source not prepared)"
  exit 0
fi

echo "==> API DevTools inject → chrome://devtools-api ..."

# --- 1) Resources (SPA catalog + tools) ---
RES_DST="$SRC/chrome/browser/resources/lowram_api_suite"
mkdir -p "$RES_DST/modules"
cp -a "$ROOT/api_suite/webui/." "$RES_DST/"

# --- 1b) Toolbox toolbar component (sits next to extensions) ---
TB_DST="$SRC/chrome/browser/resources/lowram_toolbox"
mkdir -p "$TB_DST"
cp -a "$ROOT/api_suite/toolbox_extension/." "$TB_DST/"

# --- 2) WebUI controller ---
UI_DST="$SRC/chrome/browser/ui/webui/lowram_api_suite"
mkdir -p "$UI_DST"
cp -a "$ROOT/chromium_handlers/lowram_api_suite_ui.h" "$UI_DST/lowram_api_suite_ui.h"
cp -a "$ROOT/chromium_handlers/lowram_api_suite_ui.cc" "$UI_DST/lowram_api_suite_ui.cc"

# --- 3) Wiring ---
python3 - "$SRC" <<'PY'
import re
import sys
import textwrap
from pathlib import Path

src = Path(sys.argv[1])

# --- webui_url_constants.h ---
h = src / "chrome/common/webui_url_constants.h"
if h.exists():
    t = h.read_text(encoding="utf-8", errors="replace")
    if "kChromeUIDevToolsApiHost" not in t:
        extra = (
            'inline constexpr char kChromeUIDevToolsApiHost[] = "devtools-api";\n'
            'inline constexpr char kChromeUIDevToolsApiURL[] = "chrome://devtools-api/";\n\n'
        )
        idx = t.rfind("#endif")
        if idx != -1:
            t = t[:idx] + extra + t[idx:]
            h.write_text(t, encoding="utf-8")
            print("patched webui_url_constants.h")

# --- host list for chrome://chrome-urls ---
cc = src / "chrome/common/webui_url_constants.cc"
if cc.exists():
    t = cc.read_text(encoding="utf-8", errors="replace")
    if "kChromeUIDevToolsApiHost" not in t:
        m = re.search(r"(kChromeHostURLs\[\s*\]\s*=\s*\{)", t)
        if m:
            t = t[: m.end()] + "\n    chrome::kChromeUIDevToolsApiHost," + t[m.end() :]
            cc.write_text(t, encoding="utf-8")
            print("patched webui_url_constants.cc host list")
        else:
            print("NOTE: host list pattern not found (page still works)")

# --- Register WebUIConfig / factory ---
registered = False
for rel in (
    "chrome/browser/ui/webui/chrome_web_ui_configs.cc",
    "chrome/browser/ui/webui/chrome_web_ui_controller_factory.cc",
):
    cfg = src / rel
    if not cfg.exists():
        continue
    t = cfg.read_text(encoding="utf-8", errors="replace")
    if "LowramApiSuiteUI" in t:
        registered = True
        print("already registered in", rel)
        break

    inc = '#include "chrome/browser/ui/webui/lowram_api_suite/lowram_api_suite_ui.h"\n'
    if inc not in t:
        # Prefer inserting near other webui includes
        m = re.search(r'(#include "chrome/browser/ui/webui/[^\"]+")', t)
        if m:
            t = t[: m.start()] + inc + t[m.start() :]
        else:
            t = inc + t

    if re.search(r"\bmap\.AddWebUIConfig\s*\(", t) and "LowramApiSuiteUIConfig" not in t:
        # insert after last map.AddWebUIConfig(...);
        matches = list(re.finditer(r"map\.AddWebUIConfig\([^;]+;", t))
        if matches:
            last = matches[-1]
            line = "\n  map.AddWebUIConfig(std::make_unique<LowramApiSuiteUIConfig>());"
            t = t[: last.end()] + line + t[last.end() :]
            cfg.write_text(t, encoding="utf-8")
            registered = True
            print("registered LowramApiSuiteUIConfig via map in", rel)
            break

    if not registered and re.search(r"\bAddWebUIConfig\s*\(", t) and "LowramApiSuiteUIConfig" not in t:
        matches = list(re.finditer(r"(?<!map\.)AddWebUIConfig\([^;]+;", t))
        if matches:
            last = matches[-1]
            line = "\n  AddWebUIConfig(std::make_unique<LowramApiSuiteUIConfig>());"
            t = t[: last.end()] + line + t[last.end() :]
            cfg.write_text(t, encoding="utf-8")
            registered = True
            print("registered LowramApiSuiteUIConfig in", rel)
            break

    if not registered and "GetWebUIFactoryFunction" in t:
        block = (
            "  if (url.host_piece() == kChromeUIDevToolsApiHost)\n"
            "    return &NewWebUI<LowramApiSuiteUI>;\n"
        )
        needle = "if (url.host_piece() =="
        if needle in t and "LowramApiSuiteUI" not in t:
            t = t.replace(needle, block + needle, 1)
            cfg.write_text(t, encoding="utf-8")
            registered = True
            print("registered via factory host check in", rel)
            break

if not registered:
    print("WARN: WebUI registration site not found — sources still installed")

# --- chrome/browser/ui/BUILD.gn sources ---
uib = src / "chrome/browser/ui/BUILD.gn"
if uib.exists():
    t = uib.read_text(encoding="utf-8", errors="replace")
    if "lowram_api_suite_ui.cc" not in t:
        for anchor in (
            '      "webui/settings/performance_handler.cc",',
            '      "webui/settings/settings_ui.cc",',
            '      "webui/about/about_ui.cc",',
            '      "webui/settings/lowram_local_host_handler.cc",',
        ):
            if anchor in t:
                t = t.replace(
                    anchor,
                    anchor
                    + "\n"
                    + '      "webui/lowram_api_suite/lowram_api_suite_ui.cc",\n'
                    + '      "webui/lowram_api_suite/lowram_api_suite_ui.h",',
                    1,
                )
                uib.write_text(t, encoding="utf-8")
                print("added UI sources to chrome/browser/ui/BUILD.gn")
                break
        else:
            print("WARN: could not patch chrome/browser/ui/BUILD.gn")

# --- Resources BUILD.gn ---
res_dir = src / "chrome/browser/resources/lowram_api_suite"
res_dir.mkdir(parents=True, exist_ok=True)
(res_dir / "BUILD.gn").write_text(
    textwrap.dedent(
        """\
        # LowRAM API DevTools resources — chrome://devtools-api
        import("//tools/grit/grit_rule.gni")
        import("//ui/webui/resources/tools/generate_grd.gni")

        generate_grd("build_grd") {
          grd_prefix = "lowram_api_suite"
          out_grd = "$target_gen_dir/lowram_api_suite_resources.grd"
          input_files = [
            "index.html",
            "toolbox.html",
            "app.css",
            "app.js",
            "modules/storage.js",
            "modules/env.js",
            "modules/collections.js",
            "modules/rest.js",
            "modules/jwt.js",
            "modules/json_tools.js",
            "modules/har.js",
            "modules/mock.js",
            "modules/tools_registry.js",
            "modules/toolbox.js",
          ]
          input_files_base_dir = rebase_path(".", "//")
        }

        grit("resources") {
          source = "$target_gen_dir/lowram_api_suite_resources.grd"
          deps = [ ":build_grd" ]
          outputs = [
            "grit/lowram_api_suite_resources.h",
            "grit/lowram_api_suite_resources_map.cc",
            "grit/lowram_api_suite_resources_map.h",
            "lowram_api_suite_resources.pak",
          ]
          output_dir = "$root_gen_dir/chrome"
        }
        """
    ),
    encoding="utf-8",
)

rb = src / "chrome/browser/resources/BUILD.gn"
if rb.exists():
    t = rb.read_text(encoding="utf-8", errors="replace")
    dep = '"//chrome/browser/resources/lowram_api_suite:resources"'
    if dep not in t and "lowram_api_suite" not in t:
        if "  deps = [" in t:
            t = t.replace("  deps = [", "  deps = [\n    " + dep + ",", 1)
            rb.write_text(t, encoding="utf-8")
            print("wired resources into chrome/browser/resources/BUILD.gn")
        else:
            t += f"\n# LowRAM: ensure {dep} is in the resources group deps.\n"
            rb.write_text(t, encoding="utf-8")

# --- Settings menu convenience link ---
menu = src / "chrome/browser/resources/settings/settings_menu/settings_menu.html"
if menu.exists():
    t = menu.read_text(encoding="utf-8", errors="replace")
    if "devtools-api" not in t and 'id="apiSuite"' not in t:
        m = re.search(
            r'(<a role="menuitem" id="localHost" href="/localHost"[\s\S]*?</a>)', t
        )
        if not m:
            m = re.search(
                r'(<a role="menuitem" id="workspaces" href="/workspaces"[\s\S]*?</a>)',
                t,
            )
        if m:
            extra = """
        <a role="menuitem" id="apiSuite" href="chrome://devtools-api"
            class="cr-nav-menu-item" target="_blank">
          <cr-icon icon="settings:code"></cr-icon>
          API DevTools
          <cr-ripple></cr-ripple>
        </a>"""
            menu.write_text(t[: m.end()] + extra + t[m.end() :], encoding="utf-8")
            print("added Settings menu link → chrome://devtools-api")

# --- Toolbox component extension (toolbar, next to extensions) ---
# Component extensions ship inside the binary and show an action icon like MV3 extensions.
# Registration is best-effort across Chromium versions.
tb_note = src / "chrome/browser/resources/lowram_toolbox/README_INJECT.txt"
tb_note.write_text(
    "LowRAM Toolbox component extension.\n"
    "Manifest: manifest.json\n"
    "Popup lists pinned tools; opens chrome://devtools-api/?tool=id\n"
    "Catalog pins sync via chrome.storage.local when available.\n"
    "If not auto-loaded, load as unpacked from this directory for dev builds.\n",
    encoding="utf-8",
)

# Prefer modern ComponentLoader Add hooks if present
loader_candidates = list(
    (src / "chrome/browser/extensions").rglob("component_loader.cc")
)[:3]
for loader in loader_candidates:
    t = loader.read_text(encoding="utf-8", errors="replace")
    if "lowram_toolbox" in t:
        print("toolbox already referenced in", loader)
        break
    # Soft note only — full allowlist/component registration varies by version
    if "Add(DIR_RESOURCES" in t or "AddWithName" in t or "AddComponentExtension" in t:
        marker = "\n// LowRAM: register toolbox component — see chrome/browser/resources/lowram_toolbox\n"
        if marker.strip() not in t:
            loader.write_text(t + marker, encoding="utf-8")
            print("annotated", loader, "for toolbox component (manual wire if needed)")
        break

(src / ".lowram_api_suite.stamp").write_text("ok\n", encoding="utf-8")
(src / ".lowram_toolbox.stamp").write_text("ok\n", encoding="utf-8")
print("devtools-api + toolbox inject complete")
PY

echo "Done. After build:"
echo "  Catalog:  chrome://devtools-api"
echo "  Toolbox:  toolbar icon (component) or chrome://devtools-api/toolbox.html"

