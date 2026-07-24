# LowRAM Chromium (ungoogled)

**Privacy-focused Chromium: ungoogled-chromium patches + low-RAM optimizations.**

| | |
|---|---|
| **GitHub** | https://github.com/rehandxtr/lowram-chromium |
| **Chromium fork** | https://github.com/rehandxtr/chromium |
| **Upstream privacy** | [ungoogled-chromium](https://github.com/ungoogled-software/ungoogled-chromium) **150.0.7871.181** |
| **Packaging on** | `D:\lowram-chromium-work\` → `/mnt/d/lowram-chromium-work/` |
| **Build tree on** | `~/chromium-lowram-build` (WSL ext4 — **not** D:) |

## Why build isn’t on D:

| Drive | Free | Role |
|-------|------|------|
| **D:** | ~96 GB | Project, ungoogled repos, docs |
| **WSL Linux** | ~936 GB | Chromium source + `out/` compile (fast ext4) |

`/mnt/d` (9p) is too slow and too small for a full Chromium compile.

## Layout on D:

```
D:\lowram-chromium-work\
  lowram-chromium\                 ← this repo (git)
  ungoogled-chromium\              ← privacy patches / domain sub
  ungoogled-chromium-portablelinux ← Docker build recipes
  WSL-SWAP-README.txt
```

## 1) Add 24 GB swap (do this first)

**Windows `.wslconfig`** (already created at `C:\Users\rehan\.wslconfig`):

```ini
[wsl2]
memory=6GB
swap=24GB
```

From **PowerShell**:

```powershell
wsl --shutdown
```

Then reopen WSL. Confirm: `free -h`

**Or inside WSL** (needs your sudo password):

```bash
sudo /mnt/d/lowram-chromium-work/lowram-chromium/scripts/setup-swap-24g.sh
```

## 2) Ungoogle + prepare source

```bash
source /mnt/d/lowram-chromium-work/lowram-chromium/env.sh
./scripts/ungoogled-prepare.sh
```

This will:

1. Download Chromium **lite** tarball (version pinned by ungoogled)
2. **Prune** Google prebuilt binaries (`pruning.list`)
3. Apply **ungoogled patches** (+ portablelinux patches)
4. **Domain-substitute** Google hostnames out of the tree
5. Write merged **LowRAM + ungoogled** GN args

## 3) Build (many hours)

**Docker (recommended)** — matches portablelinux CI:

```bash
export NINJA_JOBS=2   # required on ~8GB RAM
./scripts/ungoogled-build-docker.sh
```

**Native** (if you have all Debian-style deps):

```bash
export NINJA_JOBS=2
./scripts/ungoogled-build-native.sh
```

Binary: `~/chromium-lowram-build/src/out/Default/chrome`

## 4) Run with extra low-RAM flags

```bash
./scripts/launch-lowram.sh ~/chromium-lowram-build/src/out/Default/chrome
```

## What “ungoogled” removes

- Google web service dependencies and API keys  
- Safe Browsing / reporting phone-home (`safe_browsing_mode=0`)  
- Metrics, Hangouts extension, remoting, mDNS discovery fluff  
- Domain substitution over the entire source tree  
- Binary pruning of Google blobs  

Plus **LowRAM** extras: no VR/NaCl, `symbol_level=0`, no thin LTO (avoids link OOM), runtime process caps.

## Docs

- [`docs/TRACKING_REMOVAL.md`](docs/TRACKING_REMOVAL.md)  
- [`docs/MEMORY.md`](docs/MEMORY.md)  
- [`docs/BUILD.md`](docs/BUILD.md)  

## Night compile

See **[NIGHT_BUILD.md](NIGHT_BUILD.md)**. Quick start:

```bash
source env.sh
./scripts/prepare-night-build.sh   # features only, no compile
export NINJA_JOBS=2
nohup ./scripts/ungoogled-build-docker.sh > ~/chromium-lowram-build/compile-nohup.log 2>&1 &
```

## Residual trackers & built-in adblock

See **[work.md](work.md)** for the full kill-list (all browser-level items resolved).

**Settings → DNS** (`chrome://settings/dns`): default **AdGuard Parental Control** DNS-over-HTTPS; user can switch to AdGuard Default, Cloudflare, Quad9, Google, system DNS, or a custom DoH URL.

**Built-in adblock** (not an extension): native `URLLoaderThrottle` + EasyList/EasyPrivacy host lists (~105k domains) shipped in `adblock/lists/`. Injected via `scripts/inject-builtin-adblock.sh`.

## Status

| Step | Status |
|------|--------|
| Fork chromium → rehandxtr/chromium | Done |
| Move packaging → D: | Done |
| Vendor ungoogled + portablelinux | Done |
| 24GB swap | Done |
| Prepare/ungoogled source tree | Done (local) |
| Full compile (local) | **In progress** (`~/chromium-lowram-build/compile.log`) |
| GitHub Actions multi-part build | **Actions → Build LowRAM Chromium → Run workflow** |

## License

Packaging: Apache-2.0. Chromium/ungoogled: BSD-style (see their trees).
