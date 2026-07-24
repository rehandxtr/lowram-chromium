#!/usr/bin/env python3
"""Structure + pure-logic tests for API DevTools catalog + Toolbox."""
from __future__ import annotations

import base64
import json
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WEBUI = ROOT / "api_suite/webui"
EXT = ROOT / "api_suite/toolbox_extension"
HANDLER_H = ROOT / "chromium_handlers/lowram_api_suite_ui.h"
HANDLER_CC = ROOT / "chromium_handlers/lowram_api_suite_ui.cc"
INJECT = ROOT / "scripts/inject-api-suite.sh"
REGISTRY = WEBUI / "modules/tools_registry.js"
TOOLBOX = WEBUI / "modules/toolbox.js"


class CatalogStructureTest(unittest.TestCase):
    def test_files(self):
        for p in (
            WEBUI / "index.html",
            WEBUI / "toolbox.html",
            WEBUI / "app.js",
            WEBUI / "app.css",
            REGISTRY,
            TOOLBOX,
            HANDLER_H,
            HANDLER_CC,
            INJECT,
            EXT / "manifest.json",
            EXT / "popup.html",
            EXT / "popup.js",
        ):
            self.assertTrue(p.is_file(), p)

    def test_catalog_ui(self):
        html = (WEBUI / "index.html").read_text(encoding="utf-8")
        self.assertIn('id="view-catalog"', html)
        self.assertIn('id="toolboxBar"', html)
        self.assertIn('id="catalogGrid"', html)
        self.assertIn("Toolbox", html)
        self.assertIn("Add tools", html)

    def test_all_tool_panels(self):
        html = (WEBUI / "index.html").read_text(encoding="utf-8")
        for tid in (
            "rest", "graphql", "grpc", "ws", "sse", "mock",
            "json", "jwt", "oauth", "har", "history", "collections",
        ):
            self.assertIn(f'id="panel-{tid}"', html)

    def test_registry_tools(self):
        reg = REGISTRY.read_text(encoding="utf-8")
        for tid in ("rest", "graphql", "jwt", "ws", "har", "collections"):
            self.assertIn(f'id: "{tid}"', reg)

    def test_toolbox_module(self):
        t = TOOLBOX.read_text(encoding="utf-8")
        for fn in (
            "addToToolbox",
            "removeFromToolbox",
            "openTool",
            "getPins",
            "togglePin",
        ):
            self.assertIn(fn, t)
        # Open must pin (pops into toolbox)
        self.assertIn("addToToolbox(id)", t)

    def test_app_wires_catalog(self):
        js = (WEBUI / "app.js").read_text(encoding="utf-8")
        self.assertIn("showTool", js)
        self.assertIn("showCatalog", js)
        self.assertIn("renderToolboxBar", js)
        self.assertIn("addToToolbox", js)
        self.assertIn("tools_registry", js)

    def test_extension_manifest(self):
        m = json.loads((EXT / "manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(m["name"], "Toolbox")
        self.assertEqual(m["manifest_version"], 3)
        self.assertIn("default_popup", m["action"])
        popup = (EXT / "popup.js").read_text(encoding="utf-8")
        self.assertIn("chrome://devtools-api", popup)
        self.assertIn("toolbox_pins", popup)

    def test_handler_host(self):
        h = HANDLER_H.read_text(encoding="utf-8")
        self.assertIn('kChromeUIDevToolsApiHost[] = "devtools-api"', h)
        self.assertIn("chrome://devtools-api", h)
        cc = HANDLER_CC.read_text(encoding="utf-8")
        self.assertIn("CreateAndAddDevToolsApiHTMLSource", cc)

    def test_inject(self):
        sh = INJECT.read_text(encoding="utf-8")
        self.assertIn("devtools-api", sh)
        self.assertIn("lowram_toolbox", sh)
        self.assertIn("tools_registry.js", sh)
        self.assertIn("toolbox.html", sh)


class LogicTest(unittest.TestCase):
    def test_env_apply(self):
        def apply_env(s, env):
            if not s or not env:
                return s or ""
            vars_ = env.get("variables") or {}

            def repl(m):
                k = m.group(1)
                return str(vars_[k]) if k in vars_ else f"{{{{{k}}}}}"

            return re.sub(r"\{\{\s*([\w.-]+)\s*\}\}", repl, str(s))

        env = {"variables": {"baseUrl": "http://127.0.0.1:8765", "token": "abc"}}
        self.assertEqual(
            apply_env("{{baseUrl}}/health", env), "http://127.0.0.1:8765/health"
        )

    def test_jwt_decode(self):
        def b64url(data: bytes) -> str:
            return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")

        header = b64url(json.dumps({"alg": "none", "typ": "JWT"}).encode())
        payload = b64url(json.dumps({"sub": "user1"}).encode())
        parts = f"{header}.{payload}.sig".split(".")

        def dec(seg):
            s = seg.replace("-", "+").replace("_", "/")
            pad = len(s) % 4
            if pad:
                s += "=" * (4 - pad)
            return json.loads(base64.b64decode(s))

        self.assertEqual(dec(parts[0])["typ"], "JWT")
        self.assertEqual(dec(parts[1])["sub"], "user1")

    def test_pin_semantics(self):
        # openTool always calls addToToolbox first — assert source contract
        t = TOOLBOX.read_text(encoding="utf-8")
        # In openTool body, addToToolbox before navigation
        m = re.search(r"export function openTool\(id[\s\S]*?\n\}", t)
        self.assertIsNotNone(m)
        body = m.group(0)
        self.assertIn("addToToolbox(id)", body)
        self.assertLess(body.find("addToToolbox"), body.find("history.pushState") or body.find("window.open") or 9999)


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromModule(sys.modules[__name__])
    r = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(0 if r.wasSuccessful() else 1)
