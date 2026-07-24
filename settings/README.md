# LowRAM Settings additions

## DNS tab (`chrome://settings/dns`)

- **Default:** AdGuard Parental Control DNS-over-HTTPS  
  `https://family.adguard-dns.com/dns-query`  
  (plain DNS: `94.140.14.15` / `94.140.15.16`)
- **User can switch to:**
  - AdGuard DNS (ads/trackers only)
  - AdGuard Non-filtering
  - Cloudflare 1.1.1.1
  - Cloudflare Family
  - Quad9
  - Google Public DNS
  - System / OS default (Secure DNS off)
  - Custom DoH URL

Injected by `scripts/inject-dns-settings.sh` into the Chromium settings WebUI.

## Memory Tools tab (`chrome://settings/memoryTools`)

Built-in (not an extension):

1. **Lightweight architecture** — presets (Balanced / Low / Ultra) mapping to Memory Saver + discard ring
2. **Tab hibernation** — hibernate inactive tabs, per-tab hibernate/reload, links to `chrome://discards` and Task Manager
3. **Per-tab CPU / RAM** — live table (private memory footprint + process CPU %)

Injected by `scripts/inject-memory-tools.sh`.


## Workspaces tab (`chrome://settings/workspaces`)

1. **FE / BE / Research spaces** — save & restore tab sessions per workspace  
2. **Instant restore after crash** — default Continue where you left off  
3. **Multiple profiles** — list profiles + open profile manager  

Injected by `scripts/inject-workspaces.sh`.


## Tabs tab (`chrome://settings/tabFeatures`)

- Vertical tabs (Chromium `kVerticalTabs` + pref)
- Split-screen tabs (Chromium split-view)
- Container tabs (prefs + isolation design)

Injected by `scripts/inject-tab-features.sh`.

## Local Host tab (`chrome://settings/localHost`)

- Start/stop localhost static server
- Absolute document root, port, localhost-only bind

Injected by `scripts/inject-local-host.sh`.
