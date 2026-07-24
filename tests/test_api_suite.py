#!/usr/bin/env python3
"""Structure + pure-logic tests for LowRAM API Suite (no Chromium compile)."""
from __future__ import annotations

import base64
import json
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WEBUI = ROOT / "api_suite/webui"
HANDLER_H = ROOT / "chromium_handlers/lowram_api_suite_ui.h"
HANDLER_CC = ROOT / "chromium_handlers/lowram_api_suite_ui.cc"
INJECT = ROOT / "scripts/inject-api-suite.sh"

MODULES = [
    "storage.js",
    "env.js",
    "collections.js",
    "rest.js",
    "jwt.js",
    "json_tools.js",
    "har.js",
    "mock.js",
]


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


class ApiSuiteStructureTest(unittest.TestCase):
    def test_files_exist(self):
        self.assertTrue((WEBUI / "index.html").is_file())
        self.assertTrue((WEBUI / "app.js").is_file())
        self.assertTrue((WEBUI / "app.css").is_file())
        self.assertTrue(HANDLER_H.is_file())
        self.assertTrue(HANDLER_CC.is_file())
        self.assertTrue(INJECT.is_file())
        for m in MODULES:
            self.assertTrue((WEBUI / "modules" / m).is_file(), m)

    def test_index_views(self):
        html = (WEBUI / "index.html").read_text(encoding="utf-8")
        for view in (
            "rest",
            "graphql",
            "grpc",
            "ws",
            "sse",
            "mock",
            "tools",
            "har",
            "history",
        ):
            self.assertIn(f'data-view="{view}"', html)
            self.assertIn(f'id="view-{view}"', html)

    def test_index_features_labels(self):
        html = (WEBUI / "index.html").read_text(encoding="utf-8")
        for needle in (
            "Collections",
            "Environments",
            "JWT",
            "OAuth",
            "HAR",
            "WebSocket",
            "gRPC",
            "Mock",
            "Replay",
        ):
            self.assertIn(needle, html)

    def test_handler_host(self):
        h = HANDLER_H.read_text(encoding="utf-8")
        self.assertIn('kChromeUIDevToolsApiHost[] = "devtools-api"', h)
        self.assertIn("LowramApiSuiteUIConfig", h)
        self.assertIn("chrome://devtools-api", h)
        cc = HANDLER_CC.read_text(encoding="utf-8")
        self.assertIn("CreateAndAddDevToolsApiHTMLSource", cc)
        self.assertIn("connect-src", cc)
        # No nested #include inside the create function body
        body = cc.split("CreateAndAddDevToolsApiHTMLSource")[1].split("LowramApiSuiteUI::")[0]
        self.assertNotIn("#include", body)

    
    def test_inject_idempotent_markers(self):
        sh = INJECT.read_text(encoding="utf-8")
        self.assertIn("devtools-api", sh)
        self.assertIn("LowramApiSuiteUIConfig", sh)
        self.assertIn(".lowram_api_suite.stamp", sh)
        self.assertIn("generate_grd", sh)
        self.assertNotIn('kChromeUILowramApiHost[] = "lowram-api"', sh)

    
    def test_app_js_wires_protocols(self):
        js = (WEBUI / "app.js").read_text(encoding="utf-8")
        for needle in (
            "sendRest",
            "WebSocket",
            "EventSource",
            "decodeJwt",
            "historyToHar",
            "harToRequests",
            "prettyJson",
            "btnReplay",
            "btnGqlSend",
            "btnGrpcSend",
            "btnOauthAuth",
        ):
            self.assertIn(needle, js)

    def test_rest_module_auth_and_mock(self):
        rest = (WEBUI / "modules/rest.js").read_text(encoding="utf-8")
        self.assertIn("matchMock", rest)
        self.assertIn("Bearer", rest)
        self.assertIn("Basic", rest)
        self.assertIn("mock://", rest)


class ApiSuiteLogicTest(unittest.TestCase):
    """Mirror pure JS helpers in Python for offline verification."""

    def test_env_apply(self):
        # Mirrors modules/env.js applyEnv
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
        self.assertEqual(apply_env("Bearer {{token}}", env), "Bearer abc")
        self.assertEqual(apply_env("{{missing}}", env), "{{missing}}")

    def test_jwt_decode(self):
        header = b64url(json.dumps({"alg": "none", "typ": "JWT"}).encode())
        payload = b64url(json.dumps({"sub": "user1", "role": "admin"}).encode())
        token = f"{header}.{payload}.sig"

        parts = token.split(".")
        def dec(seg):
            s = seg.replace("-", "+").replace("_", "/")
            pad = len(s) % 4
            if pad:
                s += "=" * (4 - pad)
            return json.loads(base64.b64decode(s))

        h = dec(parts[0])
        p = dec(parts[1])
        self.assertEqual(h["typ"], "JWT")
        self.assertEqual(p["sub"], "user1")
        self.assertEqual(p["role"], "admin")

    def test_json_tools(self):
        raw = '{"b":1,"a":2}'
        obj = json.loads(raw)
        pretty = json.dumps(obj, indent=2)
        mini = json.dumps(obj, separators=(",", ":"))
        self.assertIn("\n", pretty)
        self.assertEqual(json.loads(mini), obj)

    def test_mock_match(self):
        mocks = [
            {"method": "GET", "path": "/health", "status": 200, "body": '{"ok":true}'},
            {"method": "POST", "path": "/v1/items", "status": 201, "body": "{}"},
        ]

        def match(mocks, method, url_str):
            path = url_str
            if url_str.startswith("mock://") or url_str.startswith("http"):
                # rough path extract
                path = url_str.split("://", 1)[-1]
                if "/" in path:
                    path = "/" + path.split("/", 1)[1]
                else:
                    path = "/"
            for x in mocks:
                if x["method"].upper() == method.upper() and (
                    path == x["path"] or path.startswith(x["path"])
                ):
                    return x
            return None

        self.assertIsNotNone(match(mocks, "GET", "mock://local/health"))
        self.assertIsNotNone(match(mocks, "GET", "/health"))
        self.assertIsNone(match(mocks, "DELETE", "/health"))
        self.assertEqual(match(mocks, "POST", "/v1/items")["status"], 201)

    def test_har_roundtrip_shape(self):
        history = [
            {
                "ts": 1_700_000_000_000,
                "method": "GET",
                "url": "https://example.com/a",
                "status": 200,
                "statusText": "OK",
                "ms": 42,
                "reqHeaders": {"Accept": "application/json"},
                "reqBody": "",
                "resHeaders": {"content-type": "application/json"},
                "resBody": '{"ok":true}',
                "mimeType": "application/json",
            }
        ]
        har = {
            "log": {
                "version": "1.2",
                "creator": {"name": "LowRAM API Suite", "version": "1.0"},
                "entries": [
                    {
                        "startedDateTime": "2023-01-01T00:00:00.000Z",
                        "time": h["ms"],
                        "request": {
                            "method": h["method"],
                            "url": h["url"],
                            "headers": [
                                {"name": k, "value": v}
                                for k, v in h["reqHeaders"].items()
                            ],
                        },
                        "response": {
                            "status": h["status"],
                            "statusText": h["statusText"],
                            "headers": [
                                {"name": k, "value": v}
                                for k, v in h["resHeaders"].items()
                            ],
                            "content": {
                                "size": len(h["resBody"]),
                                "mimeType": h["mimeType"],
                                "text": h["resBody"],
                            },
                        },
                    }
                    for h in history
                ],
            }
        }
        self.assertEqual(har["log"]["version"], "1.2")
        self.assertEqual(len(har["log"]["entries"]), 1)
        e = har["log"]["entries"][0]
        self.assertEqual(e["request"]["method"], "GET")
        self.assertEqual(e["response"]["status"], 200)

        # Import shape (harToRequests)
        reqs = []
        for i, ent in enumerate(har["log"]["entries"]):
            reqs.append(
                {
                    "name": f'{ent["request"]["method"]} {ent["request"]["url"]}'[:80],
                    "method": ent["request"]["method"],
                    "url": ent["request"]["url"],
                    "headers": [
                        {"key": h["name"], "value": h["value"], "enabled": True}
                        for h in ent["request"]["headers"]
                    ],
                }
            )
        self.assertEqual(reqs[0]["url"], "https://example.com/a")
        self.assertEqual(reqs[0]["headers"][0]["key"], "Accept")


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromModule(sys.modules[__name__])
    r = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(0 if r.wasSuccessful() else 1)
