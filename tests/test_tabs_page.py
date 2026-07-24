#!/usr/bin/env python3
from __future__ import annotations
import sys, unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
HTML = ROOT / "settings/tabs_page/tabs_page.html"
TS = ROOT / "settings/tabs_page/tabs_page.ts"
INJECT = ROOT / "scripts/inject-tab-features.sh"
DESIGN = ROOT / "docs/DESIGN_DECISIONS.md"

class TabsPageTest(unittest.TestCase):
    def test_files(self):
        self.assertTrue(HTML.is_file())
        self.assertTrue(TS.is_file())
        self.assertTrue(INJECT.is_file())

    def test_three_features(self):
        h = HTML.read_text(encoding="utf-8")
        self.assertIn("Vertical Tabs", h)
        self.assertIn("Split-screen", h)
        self.assertIn("Container tabs", h)

    def test_messages(self):
        t = TS.read_text(encoding="utf-8")
        for m in ("splitActiveTab", "getContainers", "setVerticalTabsEnabled", "exitSplitView"):
            self.assertIn(m, t)

    def test_design_doc_sections(self):
        d = DESIGN.read_text(encoding="utf-8")
        for s in ("Container Tabs", "Split-Screen", "Vertical Tabs", "Local Website Hosting"):
            self.assertIn(s, d)

if __name__ == "__main__":
    r = unittest.TextTestRunner(verbosity=2).run(
        unittest.defaultTestLoader.loadTestsFromTestCase(TabsPageTest))
    sys.exit(0 if r.wasSuccessful() else 1)
