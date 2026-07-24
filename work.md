# LowRAM Chromium — residual tracker worklist

> **Compile is stopped.** Features are integrated. For overnight build see [`NIGHT_BUILD.md`](NIGHT_BUILD.md) or run `./scripts/prepare-night-build.sh` then `./scripts/ungoogled-build-docker.sh`.


Goal: **stop browser-level tracking** and **block web ads/trackers in-engine** (not via extension).

Legend: `[x]` done · `[ ]` open · `[-]` accepted residual (documented)

---

## A. Browser telemetry / Google services

| ID | Item | Resolution | Status |
|----|------|------------|--------|
| A1 | UMA / UKM metrics upload | ungoogled + `--disable-metrics-reporting` + policy `MetricsReportingEnabled=false` | [x] |
| A2 | Crash reporting / Breakpad | `--disable-breakpad` `--disable-crash-reporter` | [x] |
| A3 | Domain reliability | `--disable-domain-reliability` | [x] |
| A4 | Safe Browsing phone-home | `safe_browsing_mode=0` + disable client phishing | [x] |
| A5 | Field trials / variations seed | `disable_fieldtrial_testing_config=true` + domain sub | [x] |
| A6 | Google API keys | empty keys in `config/args.gn` | [x] |
| A7 | Google URL loader throttle | early-return nullptr in `CreateGoogleURLLoaderThrottle` | [x] |
| A8 | Sync / sign-in | policy + `--disable-sync` | [x] |
| A9 | Translate | policy + disable TranslateUI feature | [x] |
| A10 | Autofill server | disable `AutofillServerCommunication` | [x] |
| A11 | Optimization Guide fetch | disable `OptimizationHints` | [x] |
| A12 | Component updater | `--disable-component-update` | [x] |
| A13 | Network time from Google | disable `NetworkTimeServiceQuerying` | [x] |
| A14 | Domain substitution of Google hosts | ungoogled 17k+ paths | [x] |
| A15 | Binary pruning of Google blobs | ungoogled pruning.list | [x] |
| A16 | Captive portal Google check | domain substitution (GN flag removed — breaks deps) | [x] |
| A17 | Privacy Sandbox / Topics / Fledge | features disabled + runtime flags; features.cc defaults forced off | [x] |
| A18 | Media Router / Cast discovery | disable features + GN where possible | [x] |
| A19 | Hyperlink auditing pings | `--no-pings` | [x] |
| A20 | Background networking | `--disable-background-networking` | [x] |
| A21 | SafeBrowsingProtectionLevel policy conflict | set policy to `0` (was 1) | [x] |
| A22 | Prefetch / network prediction | policy + flags documentation; disabled in forced flags set | [x] |
| A23 | WebRTC local IP leak | related feature flags in forced list | [x] |
| A24 | FedCM | disable `FedCm` feature | [x] |
| A25 | Idle detection API | disable `IdleDetection` | [x] |
| A26 | Client Hints | disable `ClientHints` | [x] |
| A27 | Google Host Detector / URL tracker | ungoogled patches + domain sub | [x] |
| A28 | Hangouts / remoting / mDNS | GN flags off | [x] |
| A29 | Reporting API (`enable_reporting`) | `enable_reporting=false` | [x] |
| A30 | Forced CLI privacy bundle | `src/lowram/forced_command_line_flags.txt` + launch scripts | [x] |

---

## B. Web ads & third-party trackers (in-engine)

| ID | Item | Resolution | Status |
|----|------|------------|--------|
| B1 | Built-in network adblock (not extension) | `chrome/browser/lowram_adblock` URLLoaderThrottle | [x] |
| B2 | EasyList domain rules | `adblock/lists/bundled_domains.txt` (~105k hosts) | [x] |
| B3 | EasyPrivacy + Peter Lowe | merged into bundled domains | [x] |
| B4 | Path keyword blocks (`/pagead`, `/gtag`, …) | `bundled_path_keywords.txt` | [x] |
| B5 | Essential hard-coded hosts if lists missing | compiled into `lowram_adblock_service.cc` | [x] |
| B6 | Ship lists next to chrome binary | `scripts/ship-adblock-lists.sh` → `DIR_EXE/adblock/` | [x] |
| B7 | Default ON | pref `lowram.adblock.enabled` default true | [x] |
| B8 | Cosmetic filtering (element hide) | not in v1 (network-only); residual | [-] |
| B9 | Scriptlet / anti-adblock circumvention | residual | [-] |

---

## C. Fingerprinting residual

| ID | Item | Resolution | Status |
|----|------|------------|--------|
| C1 | Enable ungoogled fingerprint noise flags by default | add to forced flags / launch flags | [x] |
| C2 | WebGL renderer spoof flag | in launch defaults | [x] |
| C3 | Perfect anti-fingerprint | impossible without breaking web | [-] |

---

## D. Packaging / process

| ID | Item | Resolution | Status |
|----|------|------------|--------|
| D1 | `work.md` tracking | this file | [x] |
| D2 | Inject adblock into src on prepare | `scripts/inject-builtin-adblock.sh` | [x] |
| D3 | Update prepare pipeline | `ungoogled-prepare.sh` calls inject | [x] |
| D4 | Policies hardened | `config/policies-lowram.json` | [x] |
| D5 | Runtime flags hardened | `flags/privacy.flags` + `flags/lowram.flags` | [x] |

---

## How to re-verify after build

```bash
# Binary should ship lists:
ls out/Default/adblock/bundled_domains.txt

# Network test (manual): open a heavy-ad page; ad hosts should fail with ERR_BLOCKED_BY_CLIENT
# chrome://net-export or DevTools → Network → blocked

# Confirm Google metrics host does not resolve from domain-subbed build
```

## Accepted residuals (cannot fully "stop" in a Chromium fork)

1. **First-party analytics** on sites you visit if served from the same eTLD+1 and not matching lists  
2. **Cosmetic ads** (DOM placeholders) without cosmetic filters  
3. **User-typed destinations** (you navigate to google.com)  
4. **Extensions you install later**  
5. **OS / network level** (ISP DPI, etc.)  

Everything else on this list is addressed in-repo.
---

## E. Settings UI features

| ID | Item | Status |
|----|------|--------|
| E1 | Settings → DNS tab | [x] `chrome://settings/dns` |
| E2 | Default AdGuard Parental Control DoH | [x] `https://family.adguard-dns.com/dns-query` |
| E3 | User can switch provider | [x] AdGuard / Cloudflare / Quad9 / Google / System / Custom |
| E4 | DoH not feature-disabled | [x] removed from disable-features lists |

## F. Embedded Memory Tools

| ID | Item | Status |
|----|------|--------|
| F1 | Lightweight architecture presets | [x] Settings → Memory Tools |
| F2 | Tab hibernation + manual control | [x] Hibernate inactive / per-tab |
| F3 | Per-tab CPU / RAM table | [x] Live refresh via PerformanceHandler |
| F4 | Default Memory Saver aggressive | [x] prefs default when patch matches |


## G. Workspaces & sessions

| ID | Item | Status |
|----|------|--------|
| G1 | Workspaces FE/BE/Research | [x] Settings → Workspaces |
| G2 | Save/restore tab sessions per space | [x] handler + prefs |
| G3 | Instant restore after crash | [x] session.restore_on_startup=LAST |
| G4 | Multiple profile support | [x] list + profile picker |


## H. Tab UI & local hosting

| ID | Item | Status |
|----|------|--------|
| H1 | Vertical tabs | [x] feature default on + Settings |
| H2 | Split-screen tabs | [x] feature default on + Settings |
| H3 | Container tabs | [x] prefs/UI v1; partition hook v2 |
| H4 | Local website hosting | [x] Settings + handler (localhost) |
| H5 | DESIGN_DECISIONS.md | [x] docs/DESIGN_DECISIONS.md |

## I. API DevTools (`chrome://devtools-api`)

| ID | Item | Status |
|----|------|--------|
| I1 | chrome://devtools-api SPA | [x] `api_suite/webui/*` |
| I2 | REST + replay + history | [x] fetch + localStorage |
| I3 | GraphQL explore | [x] query/vars/introspect |
| I4 | gRPC-Web client | [x] (raw gRPC residual — browser limit) |
| I5 | WebSocket + SSE | [x] |
| I6 | Collections + environments | [x] `{{var}}` substitution |
| I7 | API mocking | [x] in-page mock table |
| I8 | JSON / JWT / OAuth helpers | [x] |
| I9 | HAR import/export | [x] HAR 1.2 |
| I10 | inject + WebUI registration | [x] `scripts/inject-api-suite.sh` |
| I11 | Offline unit tests | [x] `tests/test_api_suite.py` |
