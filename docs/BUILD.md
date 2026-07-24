# Building (ungoogled + LowRAM)

## Paths

Configure via `env.sh` (or export before sourcing):

| Variable | Default | Notes |
|----------|---------|-------|
| `LOWRAM_ROOT` | repo root (auto) | This packaging repo |
| `LOWRAM_UG` | `third_party/ungoogled-chromium` | Privacy patch set |
| `LOWRAM_BUILD` | `$HOME/chromium-lowram-build` | Source + ninja out |
| `LOWRAM_SRC` | `$LOWRAM_BUILD/src` | Chromium tree |
| `NINJA_JOBS` | `2` | Keep low on 8–16 GB RAM |

```bash
source ./env.sh
```

## Pipeline

```
prepare-night-build.sh / ungoogled-prepare.sh
  downloads + prune + patches + domain sub
  inject-builtin-adblock.sh
  inject-dns-settings.sh
  write config/args.gn

ungoogled-build-docker.sh | ungoogled-build-native.sh
  toolchain + gn gen + ninja chrome
```

## Swap

Without enough swap, link/compile can OOM on low-RAM hosts. Example helper:

```bash
sudo ./scripts/setup-swap-24g.sh
```

## Disk

Expect tens of GB under `LOWRAM_BUILD` after a full build. Prefer a fast local disk.

## GitHub Actions

| Workflow | Trigger | Purpose |
|----------|---------|---------|
| Validate packaging | push/PR | Syntax + submodule pins |
| Build LowRAM Chromium | Actions → Run workflow or tag `v*` | Multi-part compile |

Free runners are limited (disk/RAM/time). Local build is more reliable for the first binary.
