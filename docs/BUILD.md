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
