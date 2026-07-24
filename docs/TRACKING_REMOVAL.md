# Tracking removal

Browser-level telemetry is different from **website** trackers (ads, pixels). This project focuses on the browser itself.

## Categories we disable

### 1. Metrics & crash uploads
| Mechanism | Action |
|-----------|--------|
| UMA / UKM | Default off via policy + flags |
| Crashpad / Breakpad upload | `--disable-breakpad`, `--disable-crash-reporter` |
| Domain reliability | `--disable-domain-reliability` |

### 2. Field trials / variations
Google ships remote feature configs. We:
- Set `disable_fieldtrial_testing_config = true` in GN
- Stub seed fetch (patch intent in `patches/privacy/0003-*`)
- Avoid Google variations endpoints in domain list

### 3. Google cloud features (need API keys)
Empty/`no` API keys in `args.gn` disable or degrade:
- Sync, Translate, many suggestions, Chrome Web Store helpers, etc.

### 4. Ad-tech web platform APIs
Runtime-disabled where possible:
- Topics API (`BrowsingTopics`)
- FLEDGE / Protected Audience (`Fledge`, `InterestGroupStorage`)
- Related “Privacy Sandbox” trial features

### 5. Network phone-home hosts
See `config/domain-blocklist.txt`. Full DNS blackhole of `*.google.com` **will break** many legitimate sites; we list specific telemetry/update hosts for packaging and optional network filters.

## What we intentionally keep (default)

| Item | Why |
|------|-----|
| HTTPS / cert verification | Security |
| Basic Safe Browsing level (policy=1) | Optional; set 0 if you want offline-only (weaker) |
| Password manager local store | Usability |
| Hardware acceleration | Performance on low-end often *better* with GPU |

## Website tracking

Install **uBlock Origin** (or similar) in the built browser. LowRAM Chromium does not ship a full adblocker content pipeline.

## Comparison

| Project | Privacy | Low RAM focus |
|---------|---------|---------------|
| Stock Chromium | Partial | No |
| ungoogled-chromium | Strong | No |
| Brave | Strong + shields | Medium |
| **LowRAM Chromium** | Strong intent | **Yes** |
