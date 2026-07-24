#!/usr/bin/env python3
from __future__ import annotations
import sys, unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
HTML = ROOT / "settings/local_host_page/local_host_page.html"
TS = ROOT / "settings/local_host_page/local_host_page.ts"
HANDLER = ROOT / "chromium_handlers/lowram_local_host_handler.cc"
INJECT = ROOT / "scripts/inject-local-host.sh"

class LocalHostPageTest(unittest.TestCase):
    def test_files(self):
        self.assertTrue(HTML.is_file())
        self.assertTrue(TS.is_file())
        self.assertTrue(HANDLER.is_file())
        self.assertTrue(INJECT.is_file())

    def test_localhost_safety(self):
        h = HTML.read_text(encoding="utf-8")
        self.assertIn("localhost only", h.lower())
        cc = HANDLER.read_text(encoding="utf-8")
        self.assertIn("localhost_only_ = true", cc)
        self.assertIn("127.0.0.1", cc)

    def test_messages(self):
        t = TS.read_text(encoding="utf-8")
        for m in ("localHostStart", "localHostStop", "localHostStatus"):
            self.assertIn(m, t)

    def test_zero_idle_default(self):
        cc = HANDLER.read_text(encoding="utf-8")
        self.assertIn("RegisterBooleanPref(kEnabled, false)", cc)

if __name__ == "__main__":
    r = unittest.TextTestRunner(verbosity=2).run(
        unittest.defaultTestLoader.loadTestsFromTestCase(LocalHostPageTest))
    sys.exit(0 if r.wasSuccessful() else 1)
