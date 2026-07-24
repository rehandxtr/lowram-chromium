#!/usr/bin/env python3
"""Offline tests for LowRAM adblock domain/path rules (no Chromium build)."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOMAINS = ROOT / "adblock" / "lists" / "bundled_domains.txt"
PATHS = ROOT / "adblock" / "lists" / "bundled_path_keywords.txt"


def load_lines(path: Path) -> set[str]:
    if not path.exists():
        return set()
    out: set[str] = set()
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip().lower()
        if not line or line.startswith("#") or line.startswith("!"):
            continue
        out.add(line)
    return out


def host_blocked(host: str, domains: set[str]) -> bool:
    host = host.lower().rstrip(".")
    if host in domains:
        return True
    # parent suffixes: a.b.c.com -> b.c.com, c.com
    pos = 0
    while True:
        pos = host.find(".", pos)
        if pos == -1:
            break
        pos += 1
        if pos >= len(host):
            break
        if host[pos:] in domains:
            return True
    return False


def path_blocked(path: str, keywords: set[str]) -> bool:
    path = path.lower()
    return any(kw in path for kw in keywords)


class AdblockRulesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.domains = load_lines(DOMAINS)
        cls.paths = load_lines(PATHS)

    def test_lists_exist_and_nonempty(self) -> None:
        self.assertTrue(DOMAINS.is_file(), f"missing {DOMAINS}")
        self.assertTrue(PATHS.is_file(), f"missing {PATHS}")
        self.assertGreater(len(self.domains), 1000, "domain list too small")
        self.assertGreater(len(self.paths), 5, "path keywords too small")

    def test_known_trackers_blocked(self) -> None:
        must = [
            "google-analytics.com",
            "doubleclick.net",
            "googlesyndication.com",
            "facebook.net",
            "scorecardresearch.com",
        ]
        for h in must:
            with self.subTest(host=h):
                self.assertTrue(
                    host_blocked(h, self.domains) or h in self.domains,
                    f"expected {h} blocked",
                )

    def test_subdomain_suffix_match(self) -> None:
        # If doubleclick.net is listed, ads.google.doubleclick.net style parents work
        if "doubleclick.net" in self.domains:
            self.assertTrue(host_blocked("g.doubleclick.net", self.domains))
            self.assertTrue(host_blocked("stats.g.doubleclick.net", self.domains))

    def test_obvious_non_tracker_hosts(self) -> None:
        # Hosts that must never appear as exact blocklist entries
        for h in (
            "example.com",
            "example.org",
            "localhost",
            "this-is-not-a-real-tracker-host.invalid",
        ):
            self.assertNotIn(h, self.domains)

    def test_path_keywords(self) -> None:
        self.assertTrue(path_blocked("/pagead/js/ads.js", self.paths) or any(
            "/pagead" in p for p in self.paths
        ))
        hits = [kw for kw in self.paths if kw in "/google-analytics/collect".lower()
                or kw in "/gtag/js"]
        # at least some analytics-ish keywords exist
        self.assertTrue(
            any("gtag" in p or "analytics" in p or "pagead" in p for p in self.paths)
        )


if __name__ == "__main__":
    # allow running without unittest discover noise
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(AdblockRulesTest)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(0 if result.wasSuccessful() else 1)
