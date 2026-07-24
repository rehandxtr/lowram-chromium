#!/usr/bin/env python3
from __future__ import annotations
import sys, unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs/DESIGN_DECISIONS.md"

REQUIRED_SECTIONS = [
    "Cross-cutting principles",
    "Built-in adblock",
    "DNS",
    "Memory Tools",
    "Workspaces",
    "Container Tabs",
    "Split-Screen",
    "Vertical Tabs",
    "Local Website Hosting",
    "Native API Development Suite",
    "Testing strategy",
    "File ownership map",
]

class DesignDecisionsTest(unittest.TestCase):
    def test_exists(self):
        self.assertTrue(DOC.is_file())

    def test_sections(self):
        text = DOC.read_text(encoding="utf-8")
        for s in REQUIRED_SECTIONS:
            with self.subTest(section=s):
                self.assertIn(s, text)

    def test_performance_principle(self):
        text = DOC.read_text(encoding="utf-8")
        self.assertIn("zero cost when idle", text.lower())

if __name__ == "__main__":
    r = unittest.TextTestRunner(verbosity=2).run(
        unittest.defaultTestLoader.loadTestsFromTestCase(DesignDecisionsTest))
    sys.exit(0 if r.wasSuccessful() else 1)
