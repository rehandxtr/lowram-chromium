# LowRAM Chromium

**Privacy-focused Chromium optimized for low-end systems and minimal RAM usage.**

| | |
|---|---|
| **Upstream source** | [rehandxtr/chromium](https://github.com/rehandxtr/chromium) (fork of [chromium/chromium](https://github.com/chromium/chromium)) |
| **Goal** | Strip tracking / Google services where possible, cut memory use on low-end PCs |
| **License** | BSD-3-Clause (Chromium) + Apache-2.0 for this packaging tree |

> **Reality check:** Chromium is ~35M+ lines of code. A full compile needs ~50–100+ GB disk, many hours of CPU, and ideally 16+ GB RAM. This repo is the **patch set, GN args, runtime flags, and build recipes** applied on top of a Chromium tag — the same model used by ungoogled-chromium, Brave, and Edge.

---

## What this project does

### 1. Privacy / anti-tracking
- Disable Google metrics, crash reporting phone-home, and field trials that phone home
- Block or neutralize common Google tracking / update / Safe Browsing phone-home endpoints (domain substitution style)
- Strip or stub Google API key usage where builds still expect keys
- Prefer local decisions over cloud “enhancements” (spellcheck, translate, etc. can be disabled)
- Disable Google host resolver / DoH forced Google providers

### 2. Low-RAM / low-end optimizations
- GN args that drop optional heavy features (Widevine optional, VR, unused codecs, etc.)
- Process model tuned for few renderers (`renderer-process-limit`, process-per-site)
- Low-end device mode and Memory Saver defaults
- Aggressive tab discarding, smaller V8 heap, reduced image cache budgets
- Optional site-isolation opt-out on very constrained machines (security trade-off — documented)

### 3. Runtime profile
Ready-to-use launch flags and enterprise policy JSON so even a stock Chromium binary can run much leaner while you build the full fork.

---

## Quick start (use existing Chromium binary — no compile)

If you only need lower RAM and less tracking **today**:

```bash
# Linux
./scripts/launch-lowram.sh /usr/bin/chromium

# Or point at chrome/ungoogled-chromium/etc.
./scripts/launch-lowram.sh /path/to/chrome
```

Flags applied are listed in [`flags/lowram.flags`](flags/lowram.flags) and [`flags/privacy.flags`](flags/privacy.flags).

Copy policies (optional, system-wide on Linux):

```bash
sudo mkdir -p /etc/chromium/policies/managed
sudo cp config/policies-lowram.json /etc/chromium/policies/managed/lowram.json
```

---

## Full build (from your Chromium fork)

### Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Disk     | 80 GB free | 150 GB+ |
| RAM      | 8 GB (+ swap) | 16–32 GB |
| CPU      | 4 cores | 8+ cores |
| OS       | Linux x86_64 (WSL2 OK) | Ubuntu 22.04/24.04 |

On ~8 GB RAM machines, use the low-parallelism build path in `scripts/build.sh` (`NINJA_JOBS=2`, `cc_wrapper` optional).

### Steps

```bash
# 1. Install depot_tools and fetch Chromium (uses your fork remote if set)
./scripts/bootstrap-depot.sh
./scripts/fetch-chromium.sh   # clones into $LOWRAM_SRC (default: ~/chromium-src)

# 2. Checkout a stable tag and apply our patches
./scripts/sync-and-patch.sh 131.0.6778.108   # example tag — pin what you need

# 3. Generate build with low-RAM + privacy GN args
./scripts/configure.sh

# 4. Compile (hours…)
./scripts/build.sh
```

Binary lands at: `$LOWRAM_SRC/src/out/LowRAM/chrome`

---

## Repository layout

```
config/
  args.gn                 # GN build arguments (features off, size/RAM)
  policies-lowram.json    # Chrome enterprise policies for privacy + memory
patches/
  privacy/                # anti-tracking / de-Google style patches
  lowmem/                 # memory budgets, process model, caches
  disable-features/       # compile-time feature removals
flags/
  lowram.flags            # runtime CLI for low memory
  privacy.flags           # runtime CLI for privacy
scripts/
  launch-lowram.sh        # zero-build launcher
  bootstrap-depot.sh
  fetch-chromium.sh
  sync-and-patch.sh
  configure.sh
  build.sh
  apply-patches.sh
docs/
  TRACKING_REMOVAL.md     # what we remove and why
  MEMORY.md               # memory strategy & trade-offs
  BUILD.md                # detailed build notes
```

---

## Memory strategy (summary)

| Lever | Effect | Trade-off |
|-------|--------|-----------|
| `--enable-low-end-device-mode` | Aggressive tab discard, lower image quality path | Slightly worse fidelity |
| `--renderer-process-limit=N` | Caps renderer processes | Stability under heavy sites |
| `--process-per-site` | Share process per eTLD+1 | Isolation reduced |
| Memory Saver / discard | Unloads background tabs | Tab reload on focus |
| Disable site isolation (optional) | Large RAM win | **Weaker security** — only for trusted low-end boxes |
| Smaller V8 / image / media caches | Lower peak RSS | More re-fetch / re-decode |
| Drop unused GN features | Smaller binary, less resident code | No VR/Cast/etc. |

Details: [`docs/MEMORY.md`](docs/MEMORY.md).

---

## Tracking removal (summary)

We target:
- UMA / UKM metrics
- Field trial seed fetch from Google
- Crash reporting upload
- Google API keys & client hints phone-home
- Default Google search / promo / NTP Google modules (replaceable)
- Domain substitution for known Google phone-home hosts (build-time list)

We do **not** claim “zero network” — websites still load third-party trackers unless you use an adblocker/uBlock. This project removes **browser-level** Google/Chromium telemetry and reduces Google service integration.

Details: [`docs/TRACKING_REMOVAL.md`](docs/TRACKING_REMOVAL.md).

---

## Relationship to ungoogled-chromium

[ungoogled-chromium](https://github.com/ungoogled-software/ungoogled-chromium) is the gold standard for privacy patches. This project:

1. Uses your own Chromium fork as the source remote.
2. Layers **low-RAM** GN args and runtime defaults on top of a similar privacy philosophy.
3. Can optionally import ungoogled-chromium patch sets (see `scripts/sync-and-patch.sh`).

---

## Status

| Component | Status |
|-----------|--------|
| GitHub Chromium fork | Done → [rehandxtr/chromium](https://github.com/rehandxtr/chromium) |
| Runtime flags + policies | Ready to use |
| GN args for low-end | Ready |
| Privacy patch stubs + domain list | Ready (apply against tagged Chromium) |
| Full CI binary builds | Not yet (needs runners with 16GB+ RAM / large disk) |

---

## Contributing

1. Prefer small, reviewable patches under `patches/`.
2. Document every privacy change in `docs/TRACKING_REMOVAL.md`.
3. Measure RSS before/after with `scripts/measure-memory.sh` when possible.

## Disclaimer

This is not affiliated with Google or the Chromium authors. Building and distributing a browser binary may have trademark implications — do not brand as “Chrome”. Use names like **LowRAM Chromium** only.
