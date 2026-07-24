#!/usr/bin/env python3
"""Sanity-check Memory Tools page sources without Chromium."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TS = ROOT / "settings" / "memory_tools_page" / "memory_tools_page.ts"
HTML = ROOT / "settings" / "memory_tools_page" / "memory_tools_page.html"


class MemoryToolsPageTest(unittest.TestCase):
    def test_files_exist(self) -> None:
        self.assertTrue(TS.is_file())
        self.assertTrue(HTML.is_file())

    def test_has_three_feature_areas(self) -> None:
        html = HTML.read_text(encoding="utf-8")
        self.assertIn("Lightweight architecture", html)
        self.assertIn("Tab hibernation", html)
        self.assertIn("Per-tab CPU / RAM", html)

    def test_calls_backend_messages(self) -> None:
        ts = TS.read_text(encoding="utf-8")
        for msg in (
            "getTabResourceStats",
            "hibernateInactiveTabs",
            "hibernateTab",
            "reloadTab",
        ):
            with self.subTest(msg=msg):
                self.assertIn(msg, ts)

    def test_memory_saver_enabled_value(self) -> None:
        ts = TS.read_text(encoding="utf-8")
        # Chromium enum: ENABLED = 2
        self.assertIn("ENABLED: 2", ts)


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(MemoryToolsPageTest)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(0 if result.wasSuccessful() else 1)
