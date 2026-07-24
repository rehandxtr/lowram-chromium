#!/usr/bin/env python3
"""Force privacy-sensitive Chromium defaults off in the source tree."""
from __future__ import annotations

import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
changes: list[str] = []

# Privacy sandbox features: default-disabled
ps = SRC / "components/privacy_sandbox/privacy_sandbox_features.cc"
if ps.exists():
    text = ps.read_text(encoding="utf-8", errors="replace")
    orig = text
    text = text.replace(
        "BASE_FEATURE_ENABLED_BY_DEFAULT",
        "BASE_FEATURE_DISABLED_BY_DEFAULT",
    )
    if text != orig:
        ps.write_text(text, encoding="utf-8")
        changes.append("privacy_sandbox_features default-disabled")

# Translate offer default off (best-effort)
for rel in [
    "components/translate/core/browser/translate_pref_names.cc",
    "components/translate/core/browser/translate_prefs.cc",
]:
    p = SRC / rel
    if not p.exists():
        continue
    text = p.read_text(encoding="utf-8", errors="replace")
    orig = text
    text = re.sub(
        r"(kOfferTranslateEnabled[^;]*BooleanPref\([^,]+,\s*)true",
        r"\1false",
        text,
    )
    if text != orig:
        p.write_text(text, encoding="utf-8")
        changes.append(f"translate default off: {rel}")

# Forced command-line flags for packaging/launch
forced = SRC / "lowram" / "forced_command_line_flags.txt"
forced.parent.mkdir(parents=True, exist_ok=True)
forced.write_text(
    "\n".join(
        [
            "--disable-breakpad",
            "--disable-crash-reporter",
            "--disable-domain-reliability",
            "--disable-client-side-phishing-detection",
            "--disable-component-update",
            "--disable-default-apps",
            "--disable-sync",
            "--disable-background-networking",
            "--no-pings",
            "--no-first-run",
            "--metrics-recording-only",
            "--disable-metrics-reporting",
            "--fingerprinting-canvas-image-data-noise",
            "--fingerprinting-canvas-measuretext-noise",
            "--fingerprinting-client-rects-noise",
            "",
        ]
    ),
    encoding="utf-8",
)
changes.append("forced_command_line_flags.txt")

print("Privacy defaults applied:")
for c in changes:
    print(" -", c)
if not changes:
    print(" - (nothing matched; flags/policies still apply at runtime)")
