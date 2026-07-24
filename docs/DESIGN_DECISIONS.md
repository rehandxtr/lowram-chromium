# LowRAM Chromium — Design Decisions

This document records **why** each product decision was made, how it maps onto
Chromium’s architecture, expected performance cost, and the concrete files we
touch. Prefer this file over tribal knowledge when reviewing PRs.

**Last updated:** 2026-07-24  
**Audience:** contributors integrating features into Chromium via this packaging
repo (`inject-*.sh` + settings WebUI + thin C++ handlers).

---

## 0. Cross-cutting principles

| Principle | Decision | Rationale |
|-----------|----------|-----------|
| P0 | **Patch packaging, not a permanent full Chromium fork tree** | Chromium is huge; we keep a small repo of scripts, WebUI, handlers, and lists applied onto a pinned ungoogled Chromium tag. |
| P1 | **Prefer Chromium primitives over reimplementation** | Reuse Memory Saver, vertical-tabs feature, split-view, session restore, `net::HttpServer`, StoragePartition. Less code, better security review. |
| P2 | **UI in `chrome://settings/*` first** | Settings WebUI is modular, testable offline (structure tests), and avoids invasive BrowserView rewrites for v1. |
| P3 | **Browser-process handlers, no extra renderer processes** | Handlers run in the browser process; no new sandboxes unless isolation requires it (containers). |
| P4 | **Performance: zero cost when idle / feature off** | Servers not started, no per-frame work, prefs gate native code paths. |
| P5 | **Privacy defaults on; power-user overrides in Settings** | Metrics off, DoH parental default, Memory Saver aggressive, restore last session. |
| P6 | **Test without full compile** | `scripts/test-without-compile.sh` validates lists, inject wiring, and page structure. Full UX needs a build. |
| P7 | **No personal paths in the published tree** | Paths resolved via `env.sh` (`LOWRAM_*`). |

### Performance budget (targets)

| Layer | Idle cost | Active cost |
|-------|-----------|-------------|
| Settings pages | 0 (lazy-loaded WebUI) | One renderer for settings tab |
| Prefs / lists | Disk once at profile load | O(1) / O(log n) lookups |
| Built-in adblock | Hash set in browser process | O(1) host check per request start |
| Local host server | 0 when stopped | One listening socket + IO thread |
| Vertical / split tabs | 0 when feature off | Existing Chromium tab-strip layout |
| API DevTools (`chrome://devtools-api`) | 0 when closed | One renderer; localStorage ≤200 history |

---

## 1. Privacy / ungoogled base

### Decision
Build on **ungoogled-chromium** patches + domain substitution + binary pruning, then add LowRAM extras.

### Why
Reimplementing de-Googling is years of work. ungoogled is the community standard and maps cleanly onto Chromium tags.

### Architecture
```
downloads.ini → prune → patches → domain_substitution → LowRAM injects → gn/ninja
```

### Files
- `third_party/ungoogled-chromium` (submodule)
- `scripts/ungoogled-prepare.sh`, `scripts/inject-*.sh`
- `config/args.gn`, `flags/*`, `config/policies-lowram.json`

### Performance
No runtime cost beyond stock Chromium minus removed Google services (often a win).

---

## 2. Built-in adblock (not an extension)

### Decision
Native `blink::URLLoaderThrottle` + host/path lists on disk next to the binary. **Not** a Web Store extension.

### Why
- Extensions cost a separate process and IPC.
- Throttles sit on the network path Chromium already uses (same place Safe Browsing hooks).
- Lists updatable without recompiling the binary.

### Architecture
```
ResourceRequest
  → ChromeContentBrowserClient::CreateURLLoaderThrottles
    → LowramAdblockThrottle
      → LowramAdblockService (unordered_set hosts + path keywords)
        → CancelWithError(ERR_BLOCKED_BY_CLIENT)
```

### Design choices
| Choice | Alternative rejected | Reason |
|--------|---------------------|--------|
| Host suffix match | Full EasyList interpreter | Full ABP engine is heavy; host+path covers majority of trackers at low RAM. |
| Lists in `DIR_EXE/adblock/` | Embed in binary | Smaller rebuilds; ship/update lists independently. |
| Process-wide singleton | Per-profile service | One list load; privacy profiles still share block rules (by design). |
| No cosmetic filtering (v1) | Full uBlock cosmetics | Cosmetic needs DOM injection → higher cost; deferred. |

### Files
- `adblock/chromium/lowram_adblock/*`
- `adblock/lists/bundled_*.txt`
- `scripts/inject-builtin-adblock.sh`
- Injects into `chrome_content_browser_client.cc`, `chrome/browser/BUILD.gn`

### Performance
- Load once: ~100k hosts → hash set (~few MB).
- Per request: lowercased host + suffix walk (few string finds).

---

## 3. Settings → DNS (AdGuard Parental default)

### Decision
Dedicated **Settings** section `chrome://settings/dns` with Secure DNS (DoH) providers; default **AdGuard Parental Control**.

### Why
- Chromium already has `prefs::kDnsOverHttpsMode` / `templates`.
- Parental default matches LowRAM “safe by default” without Safe Browsing phone-home.
- User must be able to switch (not enterprise-locked).

### Architecture
```
SettingsDnsPage (PrefsMixin)
  → setPrefValue(dns_over_https.mode/templates)
  → StubResolver / NetworkService (existing)
```
Default set in `DefaultDnsOverHttpsConfigSource` constructor when `set_up_pref_defaults`.

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| DoH only (not plain DNS UI) | System resolv.conf editor | OS DNS is platform-specific; DoH is cross-platform and encrypted. |
| Unlocked prefs (no policy force) | Managed policy | User must change provider freely. |
| Keep DoH feature enabled | Earlier disable-DoH for “privacy” | Contradicts custom DNS product goal. |

### Files
- `settings/dns_page/*`
- `scripts/inject-dns-settings.sh`
- Patch `default_dns_over_https_config_source.cc`

---

## 4. Settings → Memory Tools

### Decision
Single Settings page for: architecture presets, tab hibernation, per-tab CPU/RAM.

### Why
Chromium already has Memory Saver prefs and tab lifecycle units. We surface them in one low-RAM-focused place and add thin handlers for manual discard + metrics.

### Architecture
```
SettingsMemoryToolsPage
  → Prefs: performance_tuning.high_efficiency_mode.*
  → chrome.send → PerformanceHandler
       getTabResourceStats / hibernateTab / hibernateInactiveTabs
       → TabLifecycleUnitExternal::DiscardTab
       → RenderProcessHost::GetPrivateMemoryFootprint
```

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| Reuse Memory Saver | Custom discard engine | Same discard path, tested by Google/Chromium. |
| Ultra preset = aggressive + discard ring | New process model only | Process-per-site is launch-flag (restart); prefs apply live. |
| Poll every 5s for tab table | Continuous perfetched metrics | Avoids busy loop; cheap enough for settings page only. |
| Extend PerformanceHandler | New process | Keeps one settings IPC surface. |

### Files
- `settings/memory_tools_page/*`
- `scripts/inject-memory-tools.sh`
- Patches `performance_handler.{h,cc}`, Memory Saver prefs defaults

---

## 5. Settings → Workspaces (FE / BE / Research)

### Decision
Named workspaces store **tab URL snapshots** per space; instant crash restore via Chromium session restore LAST; multi-profile via ProfilePicker + profile list.

### Why
- Full multi-process “workspace browser” is a product (Arc/Wavebox scale).
- URL session snapshots give FE/BE/Research separation **now**, with optional profile mapping for stronger isolation later.
- Crash restore is already excellent if `session.restore_on_startup = LAST`.

### Architecture
```
Prefs: lowram.workspaces (list), lowram.active_workspace_id, lowram.instant_restore_enabled
LowramWorkspacesHandler
  save: enumerate TabStripModel URLs
  restore: BrowserWindowInterface::OpenGURL for each URL
  profiles: ProfileAttributesStorage
  picker: ProfilePicker::Show(FromEntryPoint(...))
SessionStartupPref::GetDefaultStartupType → LAST
```

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| URL list per workspace | Full SessionService fork | Simpler, stable across versions. |
| Defaults FE/BE/Research | Empty list | Zero-config for typical eng workflow. |
| Instant restore = LAST default | Prompt after crash | Matches “instant”; Chromium already serializes sessions. |
| Profile picker not auto-create FE/BE/Research profiles | Auto ProfileManager create | Creating profiles needs async UI consent; picker is explicit. |

### Files
- `settings/workspaces_page/*`
- `scripts/inject-workspaces.sh`
- `lowram_workspaces_handler.{h,cc}`

---

## 6. Container Tabs

### Decision
**Logical containers** (Personal, Work, Banking, Shopping, Custom) that isolate **site data** using Chromium **StoragePartition** partition domains, not separate OS processes per container.

### Why
- Firefox-style containers need cookie jar isolation; Chromium’s partition domain + NetworkIsolationKey is the supported isolation primitive.
- Full multi-process-per-container would explode RAM (against LowRAM goals).

### Architecture (target integration)
```
Tab → lowram.container_id (tab user data / prefs map)
  → StoragePartitionConfig(partition_domain = "lowram_c_<id>")
  → separate cookies, localStorage, cache for that container
Browser process only; renderer unchanged
```

### v1 scope (this repo)
- Settings UI to manage containers and default container for new tabs
- Prefs: `lowram.containers`, `lowram.default_container_id`, `lowram.containers_enabled`
- Handler APIs: list/create/delete containers; open URL in container (new tab with metadata)
- **Phase-2 code path** (documented hook): attach container id on WebContents creation and select StoragePartition — requires careful `ChromeContentBrowserClient` partition hooks

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| StoragePartition domain | Full Profile per container | Profiles are heavy (extensions, prefs copy). |
| Soft isolation v1 (prefs + UX) | Ship incomplete partition hooks | Avoid shipping half-broken cookie isolation; UI + prefs first, partition wiring gated. |
| No extension process | WebExtension containers | Contradicts “native / low overhead”. |

### Performance
- Off: zero.
- On: extra partitions only for containers that have been used (lazy partition creation is Chromium default).

### Files
- `settings/tabs_page/*` (Containers section)
- `scripts/inject-tab-features.sh`
- Handler methods on `LowramTabFeaturesHandler`

---

## 7. Split-Screen Tabs

### Decision
**Enable and surface Chromium’s existing split-view / split-tab infrastructure** rather than invent a second layout engine.

### Why
M150+ already contains `SplitTabsToolbarButton`, `split_tabs::`, `IDC_SPLIT_TAB`, and layout menu models. Rebuilding side-by-side WebViews would fight BrowserView for years.

### Architecture
```
Feature flags: tabs::kSplitViewHorizontal (+ related enabled where safe)
User action: chrome::ExecuteCommand(IDC_SPLIT_TAB) / toolbar button (upstream)
Settings: toggle lowram.split_tabs_enabled → enables features + documents UX
```

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| Upstream split tabs | Custom dual WebContents pane | Less layout bugs; security (one BrowserView). |
| Settings toggle defaults **on** for LowRAM desktop | Always force | Users with tiny screens can disable. |
| No third pane v1 | n-way split | Complexity vs benefit. |

### Performance
Same as Chromium split view: two visible tabs kept alive (RAM cost of two active pages — inherent).

### Files
- `settings/tabs_page/*` (Split section)
- `inject-tab-features.sh` enables `kSplitViewHorizontal` by default in `tabs/features.cc`

---

## 8. Vertical Tabs

### Decision
**Enable Chromium `tabs::kVerticalTabs` feature** and bind Settings toggle to pref `vertical_tabs.enabled`.

### Why
Vertical tab strip already exists in-tree (state controller, colors, IPH). LowRAM benefits: denser tab list, less horizontal chrome on wide monitors; no custom Views rewrite.

### Architecture
```
BASE_FEATURE(kVerticalTabs) → ENABLED_BY_DEFAULT (LowRAM patch)
Pref: vertical_tabs.enabled (Chromium pref)
Settings toggle ↔ pref
IsVerticalTabsFeatureEnabled() gates BrowserView layout
```

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| Upstream vertical tabs | Side panel tab list WebUI | Native strip keeps drag/drop, groups, a11y. |
| Feature on by default, pref still user-toggleable | Force vertical always | Accessibility / muscle memory. |

### Performance
Layout change only; no extra processes. Slightly different paint path (Chromium-maintained).

### Files
- `settings/tabs_page/*`
- Patch `chrome/browser/ui/tabs/features.cc` (`kVerticalTabs` default enabled)
- Pref already in `pref_names.h` (`kVerticalTabsEnabled`)

---

## 9. Local Website Hosting

### Decision
Built-in **localhost-only** static file server using Chromium’s `net::HttpServer`, controlled from Settings, **stopped by default**.

### Why
- Devs often need `python -m http.server`; embedding avoids external tools.
- `net::HttpServer` is already linked into the browser for various debug UIs.
- Bind **127.0.0.1 only** — never 0.0.0.0 by default (security).

### Architecture
```
LowramLocalHostHandler (browser process)
  Start: TCPServerSocket listen 127.0.0.1:port
       → net::HttpServer + Delegate serving files under allowed root
  Stop: destroy server
Prefs: lowram.local_host.{enabled,port,root_path,bind_localhost_only}
```

### Design choices
| Choice | Alternative | Reason |
|--------|-------------|--------|
| Localhost only default | LAN bind | Prevent accidental exposure of home dirs. |
| Static files only (v1) | CGI/PHP | Attack surface; out of scope. |
| Explicit Start/Stop | Always-on server | Zero idle cost; user intent. |
| Path allowlist = user-selected directory | Serve entire $HOME | Security. |
| No TLS v1 | HTTPS local | Complexity; localhost HTTP is OK for dev. |

### Performance
- Stopped: 0.
- Running: one accept loop on IO thread; serves files on demand.

### Files
- `settings/local_host_page/*`
- `scripts/inject-local-host.sh` + `lowram_local_host_handler.{h,cc}`

---

## 10. API DevTools (`chrome://devtools-api`)

### Decision
Ship a **Postman-like API client as a first-party WebUI** at **`chrome://devtools-api`** (DevTools family URL, not a LowRAM-branded host and not a Settings subpage). Not an extension and not a separate Electron app.

### Why
- Developers expect tooling next to **DevTools** (`chrome://inspect`, net internals, etc.), not a custom product chrome page.
- Leaving for Postman/Insomnia breaks flow and duplicates TLS/cookie context.
- Pure client-side SPA (fetch, WebSocket, EventSource, localStorage) is **fully testable without compiling Chromium**.
- Thin C++ surface: only `WebUIController` + resource pack + CSP overrides for `connect-src *` (CORS still applies).
- Zero idle cost: nothing runs until the user opens the page.

### URL choice
| URL | Status |
|-----|--------|
| `chrome://devtools-api` | **Canonical** (this change) |
| `chrome://lowram-api` | Removed — too product-branded |
| Inside F12 DevTools panel | Residual v2 (devtools-frontend module) |

### Scope (v1)

| Capability | Implementation |
|------------|----------------|
| REST | `fetch` + method/URL/params/headers/body + replay |
| GraphQL | POST query + variables; optional introspection query |
| gRPC | **gRPC-Web** only (browser cannot speak raw HTTP/2 gRPC) |
| WebSocket | `WebSocket` client + message log |
| SSE | `EventSource` monitor |
| Collections / envs | localStorage; `{{var}}` substitution |
| Mock server | In-page route table; `mock://` or path match intercepts REST |
| JSON tools | Pretty / minify / validate |
| JWT | Decode header+payload (no signature verify in-browser) |
| OAuth 2.0 | Authorize URL builder + code exchange helper (CORS-limited) |
| History | Last 200 requests; load / replay |
| HAR | Import DevTools HAR → collection; export history as HAR 1.2 |

### Architecture
```
chrome://devtools-api
  → LowramApiSuiteUI (browser process WebUIController)
    → WebUIDataSource (SPA: index.html, app.js, modules/*)
      → renderer: fetch / WS / SSE to targets (CORS rules apply)
      → localStorage: collections, environments, history, mocks
```

### Design choices

| Choice | Alternative | Reason |
|--------|-------------|--------|
| SPA WebUI | Polymer settings subpage | Full-screen IDE-like UX; multi-protocol panels |
| Client-side networking | Browser-process proxy for all requests | Simpler security review; cookies/CORS match real web apps |
| gRPC-Web not raw gRPC | Embed native gRPC stack | Raw gRPC needs HTTP/2 trailers Chromium renderer cannot open freely |
| localStorage persistence | LevelDB / prefs JSON | Enough for v1; portable offline tests |
| Mock in renderer | Real localhost mock server | Zero ports; pairs with Local Host when needed |
| JWT display-only | Full crypto verify | Verify needs JWKS fetch + crypto surface; out of v1 |

### Performance
- Idle (page closed): **0**.
- Open: one settings-like renderer; storage O(history ≤ 200).
- No background polling.

### Security notes
- CSP allows broad `connect-src` so users can hit local and remote APIs; this is intentional for a dev tool.
- Secrets in environments live in **profile localStorage** (not synced to Google — we disable sync).
- OAuth confidential clients still need a backend; the helper is for public clients / manual paste.

### Files
- `api_suite/webui/*` — SPA
- `chromium_handlers/lowram_api_suite_ui.{h,cc}` — WebUI controller
- `scripts/inject-api-suite.sh` — copy + register `chrome://devtools-api`
- `tests/test_api_suite.py`

### Residuals (v2+)
- Sync collections across devices (optional, privacy-preserving)
- Native gRPC via browser-process side channel
- Cookie jar inspector tied to DevTools
- OpenAPI import
- Collection runner / assertions scripting

---

## 11. Testing strategy

| Layer | Tool | Compile needed? |
|-------|------|-----------------|
| Lists / page structure / injects / API suite logic | `test-without-compile.sh` | No |
| Flags smoke | `--with-browser` | Prebuilt chromium OK |
| Containers isolation / vertical layout / split / server / chrome://devtools-api grit pack | Built `chrome` | Yes |

---

## 12. Phased delivery matrix

| Feature | v1 (this change) | v2+ |
|---------|------------------|-----|
| Container Tabs | Prefs + Settings UX + handler scaffolding | StoragePartition bind on WebContents |
| Split-Screen | Enable Chromium split features + Settings | Toolbar polish / restore |
| Vertical Tabs | Feature default on + pref Settings | Density/collapsed strip prefs |
| Local Host | Full start/stop static server + Settings | Custom headers, SPA fallback, TLS |
| API Suite | Full SPA + chrome:// registration + mocks/HAR/JWT/OAuth helper | OpenAPI, native gRPC, collection runner |

---

## 13. Security notes

1. **Local host** must never default to non-loopback.
2. **Containers** must not claim isolation until partition hooks ship (UI labels v1 as “Workspace labels / upcoming isolation”).
3. **DoH** providers can see hostnames — document provider trust.
4. **Session restore** restores URLs only for workspaces; cookies follow profile/container rules.
5. **API DevTools** stores tokens in localStorage; treat the profile directory as sensitive. Broad `connect-src` is for developers only.

---

## 14. File ownership map (inject scripts)

| Script | Responsibility |
|--------|----------------|
| `inject-builtin-adblock.sh` | Adblock sources + throttle wire |
| `inject-dns-settings.sh` | DNS page + DoH defaults |
| `inject-memory-tools.sh` | Memory Tools page + PerformanceHandler |
| `inject-workspaces.sh` | Workspaces page + session LAST + profiles |
| `inject-tab-features.sh` | Containers / split / vertical Settings + feature defaults |
| `inject-local-host.sh` | Local host Settings + HttpServer handler |
| `inject-api-suite.sh` | `chrome://devtools-api` SPA + WebUI controller |

All are invoked from `prepare-night-build.sh` / `ungoogled-prepare.sh`.
