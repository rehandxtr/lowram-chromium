#!/usr/bin/env python3
"""Sanity-check Workspaces page + inject artifacts without compiling."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TS = ROOT / "settings" / "workspaces_page" / "workspaces_page.ts"
HTML = ROOT / "settings" / "workspaces_page" / "workspaces_page.html"
INJECT = ROOT / "scripts" / "inject-workspaces.sh"


class WorkspacesPageTest(unittest.TestCase):
    def test_files_exist(self) -> None:
        self.assertTrue(TS.is_file())
        self.assertTrue(HTML.is_file())
        self.assertTrue(INJECT.is_file())

    def test_default_spaces(self) -> None:
        html = HTML.read_text(encoding="utf-8")
        self.assertIn("Frontend", html)
        self.assertIn("Backend", html)
        self.assertIn("Research", html)
        ts = TS.read_text(encoding="utf-8")
        for space in ("fe", "be", "research"):
            self.assertIn(space, ts)

    def test_instant_restore(self) -> None:
        html = HTML.read_text(encoding="utf-8")
        self.assertIn("Instant restore after crash", html)
        ts = TS.read_text(encoding="utf-8")
        self.assertIn("session.restore_on_startup", ts)
        self.assertIn("RESTORE_LAST", ts)

    def test_multi_profile(self) -> None:
        html = HTML.read_text(encoding="utf-8")
        self.assertIn("Multiple profiles", html)
        ts = TS.read_text(encoding="utf-8")
        self.assertIn("openProfilePicker", ts)
        self.assertIn("getProfiles", ts)

    def test_session_messages(self) -> None:
        ts = TS.read_text(encoding="utf-8")
        for msg in (
            "getWorkspaces",
            "saveWorkspaceFromTabs",
            "restoreWorkspace",
            "activateWorkspace",
            "createWorkspace",
            "setInstantRestore",
        ):
            with self.subTest(msg=msg):
                self.assertIn(msg, ts)

    def test_inject_script_has_handler(self) -> None:
        text = INJECT.read_text(encoding="utf-8")
        self.assertIn("LowramWorkspacesHandler", text)
        self.assertIn("SessionStartupPref::LAST", text)
        self.assertIn("kRestoreLastSession", text)


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(WorkspacesPageTest)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(0 if result.wasSuccessful() else 1)
