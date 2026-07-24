# Building LowRAM Chromium

## Why not just `git clone` the GitHub fork?

[rehandxtr/chromium](https://github.com/rehandxtr/chromium) is a full fork of the GitHub mirror. Real builds still need:

1. **depot_tools** (`fetch`, `gclient`, `gn`, `autoninja`)
2. **DEPS** third_party checkouts (tens of GB beyond `src/`)
3. Often **googlesource.com** for reliable `gclient sync`

Use the GitHub fork for browsing history, PRs, and optional `git remote` push of your patched branches.

## Disk layout

```
~/depot_tools/
~/chromium-src/          # LOWRAM_SRC
  .gclient
  src/                   # main tree
    out/LowRAM/          # build output
```

## 8 GB RAM machines (including this WSL host)

```bash
export NINJA_JOBS=2
# Consider zram or 16GB+ swap
./scripts/build.sh
```

Linking `chrome` can still peak high; if OOM-killed, add swap:

```bash
sudo fallocate -l 16G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

## Windows

Prefer building on Linux/WSL2. Native Windows builds need Visual Studio and different depot_tools setup — see upstream Chromium docs.

## Time

Cold build: often **4–12+ hours** depending on CPU. Incremental is much faster.

## Updating

```bash
./scripts/sync-and-patch.sh <new-tag>
./scripts/configure.sh
./scripts/build.sh
```

Refresh failing patches under `patches/**` when hunks miss.
