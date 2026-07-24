# LowRAM Chromium (ungoogled)

**Privacy-focused Chromium optimized for low-end systems and low RAM.**

| | |
|---|---|
| **GitHub** | https://github.com/rehandxtr/lowram-chromium |
| **Upstream privacy** | [ungoogled-chromium](https://github.com/ungoogled-software/ungoogled-chromium) |
| **License** | Packaging Apache-2.0 · Chromium/ungoogled BSD-style |

> Chromium is huge. Full compile needs ~50–100+ GB disk, many hours of CPU, and ideally 16+ GB RAM (or plenty of swap). This repo is the **patch set, GN args, runtime flags, settings, and build recipes**.

---

## Design decisions

See **[docs/DESIGN_DECISIONS.md](docs/DESIGN_DECISIONS.md)** for architecture, performance, and file maps for every feature (adblock, DNS, memory tools, workspaces, containers, split/vertical tabs, local host, **API DevTools**).

## Test without compiling

```bash
./scripts/test-without-compile.sh
./scripts/test-without-compile.sh --with-browser   # optional system Chromium smoke
```

See [`tests/README.md`](tests/README.md).

## Night compile

See **[NIGHT_BUILD.md](NIGHT_BUILD.md)**. Quick start:

```bash
source ./env.sh
./scripts/prepare-night-build.sh   # features only, no compile
export NINJA_JOBS=2
nohup ./scripts/ungoogled-build-docker.sh > "${LOWRAM_BUILD}/compile-nohup.log" 2>&1 &
```

## Residual trackers & built-in adblock

See **[work.md](work.md)** for the full kill-list (browser-level items resolved).

**Settings → Tabs** (`chrome://settings/tabFeatures`): vertical tabs, split-screen, container tabs.

**Settings → Local Host** (`chrome://settings/localHost`): localhost-only static file server.

**API DevTools** (`chrome://devtools-api`): catalog of all built-in tools. Pin them into a **Toolbox** (toolbar icon next to extensions). Open any tool from the catalog and it pops into the Toolbox. REST, GraphQL, gRPC-Web, WS, SSE, mocks, JWT/JSON/OAuth, HAR, history, collections.

**Settings → Workspaces** (`chrome://settings/workspaces`): FE / BE / Research session spaces, instant crash restore, multi-profile manager.

**Settings → Memory Tools** (`chrome://settings/memoryTools`): lightweight architecture presets, tab hibernation with manual control, per-tab CPU/RAM.

**Settings → DNS** (`chrome://settings/dns`): default **AdGuard Parental Control** DNS-over-HTTPS; user can switch to AdGuard Default, Cloudflare, Quad9, Google, system DNS, or a custom DoH URL.

**Built-in adblock** (not an extension): native `URLLoaderThrottle` + EasyList/EasyPrivacy host lists (~105k domains) shipped in `adblock/lists/`. Injected via `scripts/inject-builtin-adblock.sh`.

## What this project does

### Privacy / anti-tracking
- ungoogled-chromium patches, domain substitution, binary pruning
- Metrics, sync, Safe Browsing phone-home, Topics/Fledge disabled by default
- Empty Google API keys in GN args

### Low-RAM
- GN args for smaller/official-ish build without ThinLTO/CFI OOM risk
- Runtime: low-end device mode, process limits, Memory Saver

### Built-in DNS settings
- Sidebar **DNS** tab with selectable DoH providers

---

## Layout

```
config/            GN args, policies
flags/             runtime CLI flags
adblock/           built-in adblock engine + filter lists
api_suite/         chrome://devtools-api SPA (Postman-like)
settings/          extra Settings UI (DNS, memory, workspaces, tabs, local host)
chromium_handlers/ thin C++ WebUI / settings handlers
patches/           privacy / lowmem patch series
scripts/           prepare, inject, build, launch, test-without-compile
third_party/       ungoogled-chromium (+ portablelinux) submodules
docs/              DESIGN_DECISIONS, BUILD, MEMORY, TRACKING_REMOVAL
tests/             offline unit tests (no Chromium compile)
```

Set build location (optional):

```bash
export LOWRAM_BUILD="$HOME/chromium-lowram-build"   # default
source ./env.sh
```

Build tree should live on a **fast local filesystem** with enough free space (not a slow network/9p mount if you can avoid it).

---

## Quick start (existing Chromium binary — no compile)

```bash
./scripts/launch-lowram.sh /path/to/chromium
```

Optional policies (Linux):

```bash
sudo mkdir -p /etc/chromium/policies/managed
sudo cp config/policies-lowram.json /etc/chromium/policies/managed/lowram.json
```

---

## Full build

```bash
source ./env.sh
./scripts/prepare-night-build.sh
export NINJA_JOBS=2   # use low parallelism on ≤8–16 GB RAM
./scripts/ungoogled-build-docker.sh
```

Binary: `$LOWRAM_SRC/out/Default/chrome`

Requirements (typical): large free disk, multi-core CPU, 8 GB+ RAM with swap (24 GB swap recommended on low-RAM hosts).

---

## Status

| Step | Status |
|------|--------|
| ungoogled pipeline + patches | Ready |
| Built-in adblock | Ready |
| Settings → DNS (AdGuard Parental default) | Ready |
| API DevTools (`chrome://devtools-api`) | Ready (inject + SPA; needs build for grit pack) |
| Low-RAM / privacy flags & policies | Ready |
| Full compile | Run when ready — see NIGHT_BUILD.md |

## Disclaimer

Not affiliated with Google or the Chromium authors. Do not brand binaries as “Chrome”.
