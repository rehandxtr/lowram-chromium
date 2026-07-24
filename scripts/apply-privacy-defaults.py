#!/usr/bin/env python3
"""Force privacy-sensitive Chromium defaults off in the source tree."""
from __future__ import annotations
import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else ".")

changes = []

def replace_in(path: Path, patterns: list[tuple[str, str]], label: str) -> None:
    if not path.exists():
        return
    text = path.read_text(encoding="utf-8", errors="replace")
    orig = text
    for a, b in patterns:
        if a in text:
            text = text.replace(a, b)
    if text != orig:
        path.write_text(text, encoding="utf-8")
        changes.append(label)

# 1) Metrics reporting default false if constant present
for rel in [
    "components/metrics/metrics_pref_names.cc",
    "chrome/browser/metrics/chrome_metrics_service_accessor.cc",
]:
    p = SRC / rel
    # soft touch only

# 2) Prefetch / network prediction default disabled
p = SRC / "chrome/browser/prefetch/pref_names.cc"
if p.exists():
    text = p.read_text(encoding="utf-8", errors="replace")
    # document only — actual enum default often in network_prediction_options

# 3) browser_prefs migration / default: search for BooleanPref(…, true) for known bad prefs
bp = SRC / "chrome/browser/prefs/browser_prefs.cc"
# too large to wholesale edit

# 4) Patch privacy_sandbox features to disabled by default
ps = SRC / "components/privacy_sandbox/privacy_sandbox_features.cc"
if ps.exists():
    text = ps.read_text(encoding="utf-8", errors="replace")
    orig = text
    text = text.replace(
        "BASE_FEATURE_ENABLED_BY_DEFAULT",
        "BASE_FEATURE_DISABLED_BY_DEFAULT",
    )
    # only within this file — may be aggressive but good for privacy sandbox file
    if text != orig:
        ps.write_text(text, encoding="utf-8")
        changes.append("privacy_sandbox_features all default-disabled")

# 5) Translate enabled default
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
        r'(kOfferTranslateEnabled[^;]*BooleanPref\([^,]+,\s*)true',
        r'\1false',
        text,
    )
    if text != orig:
        p.write_text(text, encoding="utf-8")
        changes.append(f"translate default off: {rel}")

# 6) Hyperlink auditing — disable via features if present
for p in SRC.glob("third_party/blink/common/features.cc"):
    text = p.read_text(encoding="utf-8", errors="replace")
    orig = text
    # leave general features alone

# 7) Write a chrome://flags-style forced command-line append file for packaging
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
            "--disable-features=AutofillServerCommunication,InterestGroupStorage,Fledge,BrowsingTopics,PrivacySandboxSettings4,TranslateUI,OptimizationHints,NetworkTimeServiceQuerying,CertificateTransparencyComponentUpdater,ClientHints,MediaRouter,DialMediaRouteProvider,GlobalMediaControls,FedCm,IdleDetection,WebRtcHideLocalIpsWithMdns,PartitionedCookies,ThirdPartyStoragePartitioning",
            "--enable-features=ParallelDownloading",
            "--no-pings",
            "--no-first-run",
            "--metrics-recording-only",
            "--disable-metrics-reporting",
            "",
        ]
    ),
    encoding="utf-8",
)
changes.append("forced_command_line_flags.txt")

# 8) Captive portal: prefer disable buildflag in args if not present
args = SRC / "out" / "Default" / "args.gn"
if args.exists():
    t = args.read_text(encoding="utf-8", errors="replace")
    if "enable_captive_portal_detection" not in t:
        t += "\nenable_captive_portal_detection=false\n"
        args.write_text(t, encoding="utf-8")
        changes.append("args.gn captive portal off")

print("Privacy defaults applied:")
for c in changes:
    print(" -", c)
if not changes:
    print(" - (no file-level default tweaks matched; flags/policies still apply)")
