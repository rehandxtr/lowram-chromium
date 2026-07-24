#!/usr/bin/env python3
"""Sanity-check DNS page provider table without Chromium."""
from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DNS_TS = ROOT / "settings" / "dns_page" / "dns_page.ts"

EXPECTED = {
    "adguard_family": "family.adguard-dns.com",
    "adguard_default": "dns.adguard-dns.com",
    "cloudflare": "cloudflare-dns.com",
    "quad9": "quad9.net",
}


class DnsProvidersTest(unittest.TestCase):
    def test_dns_page_exists(self) -> None:
        self.assertTrue(DNS_TS.is_file())

    def test_default_is_adguard_family(self) -> None:
        text = DNS_TS.read_text(encoding="utf-8")
        self.assertRegex(text, r"DEFAULT_PROVIDER\s*=\s*['\"]adguard_family['\"]")
        self.assertIn("family.adguard-dns.com", text)

    def test_providers_have_https_templates(self) -> None:
        text = DNS_TS.read_text(encoding="utf-8")
        for key, needle in EXPECTED.items():
            with self.subTest(provider=key):
                self.assertIn(key, text)
                self.assertIn(needle, text)
        # all templates in object should be https or empty for system
        templates = re.findall(r'templates:\s*[\'"]([^\'"]*)[\'"]', text)
        self.assertGreater(len(templates), 3)
        for t in templates:
            if t:
                self.assertTrue(t.startswith("https://"), t)


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(DnsProvidersTest)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(0 if result.wasSuccessful() else 1)
