# Night build instructions

Compile is **stopped**. Features are integrated into the tree. Do this overnight.

## One-time prepare (if you change code)

```bash
source /mnt/d/lowram-chromium-work/lowram-chromium/env.sh
./scripts/prepare-night-build.sh
```

## Start compile (Docker, ~8 hours, NINJA_JOBS=2)

```bash
source /mnt/d/lowram-chromium-work/lowram-chromium/env.sh
export NINJA_JOBS=2
# 24GB swap must be active: free -h
nohup ./scripts/ungoogled-build-docker.sh \
  > ~/chromium-lowram-build/compile-nohup.log 2>&1 &

tail -f ~/chromium-lowram-build/compile-nohup.log
```

## After success

```bash
ls -lh ~/chromium-lowram-build/src/out/Default/chrome
./scripts/ship-adblock-lists.sh ~/chromium-lowram-build/src/out/Default
./scripts/launch-lowram.sh ~/chromium-lowram-build/src/out/Default/chrome
```

## Feature checklist baked in

| Feature | Where |
|---------|--------|
| ungoogled patches + domain sub | already on `~/chromium-lowram-build/src` |
| Built-in adblock (native, not plugin) | `chrome/browser/lowram_adblock` |
| ~105k filter domains | `out/Default/adblock/` |
| Low-RAM GN args | `config/args.gn` → `out/Default/args.gn` |
| Privacy policies | `config/policies-lowram.json` |
| Runtime flags | `flags/*.flags` + `lowram/forced_command_line_flags.txt` |
| Tracker worklist | `work.md` |
| Settings → DNS tab | `chrome://settings/dns` (default AdGuard Parental Control) |

## Stop a running compile

```bash
docker stop $(docker ps -q --filter ancestor=chromium-builder:trixie-slim)
```
