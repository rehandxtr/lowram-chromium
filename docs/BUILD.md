# Building (ungoogled + LowRAM)

## Paths

| Variable | Default | Notes |
|----------|---------|-------|
| `LOWRAM_ROOT` | `/mnt/d/lowram-chromium-work/lowram-chromium` | Git packaging repo |
| `LOWRAM_UG` | `.../ungoogled-chromium` | Privacy patch set |
| `LOWRAM_BUILD` | `/home/rehan/chromium-lowram-build` | Source + ninja out |
| `NINJA_JOBS` | `2` | Use 2 on 8GB RAM + 24GB swap |

```bash
source /mnt/d/lowram-chromium-work/lowram-chromium/env.sh
```

## Pipeline

```
ungoogled-prepare.sh
  downloads.py retrieve/unpack
  prune_binaries.py
  patches.py apply  (ungoogled + portablelinux + lowram)
  domain_substitution.py apply
  write config/args.gn

ungoogled-build-docker.sh | ungoogled-build-native.sh
  toolchain (clang/rust/sysroot)
  gn gen
  ninja -j$NINJA_JOBS chrome
```

## Swap

Without ~24GB swap, link/compile will OOM-kill on 8GB hosts.

## Disk

Expect **40–80+ GB** under `LOWRAM_BUILD` after a full build. That is why the tree is **not** on D: (~96GB free and slow).

## GitHub Actions

Workflows:

| Workflow | Trigger | Purpose |
|----------|---------|---------|
| `Validate packaging` | push/PR to main | Syntax + submodule pins |
| `Build LowRAM Chromium` | **Actions → Run workflow** or tag `v*` | Full multi-part compile |

Chromium cannot finish in one 6-hour free runner job. The build workflow:

1. Builds the Debian Docker toolchain image  
2. Downloads + ungoogles + `gn gen`  
3. Continues `ninja` across up to **10 chained jobs** (~5h each) with a zstd build cache artifact between jobs  
4. Uploads `lowram-chromium-linux-x64.tar.xz` when `chrome` exists  

### Run on GitHub

1. Open https://github.com/rehandxtr/lowram-chromium/actions  
2. Select **Build LowRAM Chromium** → **Run workflow**  
3. Leave `ninja_jobs=2` on free runners  
4. Wait (can take 1–2+ days of wall clock with queue time)

### Limits / caveats

- Free `ubuntu-latest` has ~16GB RAM and limited disk — we free disk aggressively  
- Build cache artifacts must stay under GitHub’s size limits; if upload fails, use a [larger runner](https://docs.github.com/en/actions/using-github-hosted-runners/about-larger-runners) or self-hosted runner  
- Local build on WSL with 24GB swap is often more reliable for the first binary  

### Local (this machine)

```bash
source /mnt/d/lowram-chromium-work/lowram-chromium/env.sh
export NINJA_JOBS=2
# already prepared; compile:
/mnt/d/lowram-chromium-work/lowram-chromium/scripts/ungoogled-build-docker.sh
```
