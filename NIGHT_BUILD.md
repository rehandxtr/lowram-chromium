# Night build instructions

Features are integrated into the source tree. Compile when you have time (~many hours).

## Prepare (features only, no compile)

From the **repository root**:

```bash
source ./env.sh
./scripts/prepare-night-build.sh
```

Optional overrides:

```bash
export LOWRAM_BUILD="$HOME/chromium-lowram-build"   # default
export NINJA_JOBS=2
```

## Start compile (Docker)

```bash
source ./env.sh
export NINJA_JOBS=2
# Confirm swap if on a low-RAM machine: free -h

nohup ./scripts/ungoogled-build-docker.sh \
  > "${LOWRAM_BUILD}/compile-nohup.log" 2>&1 &

tail -f "${LOWRAM_BUILD}/compile-nohup.log"
```

## After success

```bash
./scripts/ship-adblock-lists.sh "${LOWRAM_SRC}/out/Default"
./scripts/launch-lowram.sh "${LOWRAM_SRC}/out/Default/chrome"
```

## Feature checklist

| Feature | Where |
|---------|--------|
| ungoogled patches + domain sub | prepared under `$LOWRAM_SRC` |
| Built-in adblock (native) | `chrome/browser/lowram_adblock` |
| Filter domains | `out/Default/adblock/` |
| Low-RAM GN args | `config/args.gn` |
| Privacy policies | `config/policies-lowram.json` |
| Runtime flags | `flags/*.flags` |
| Settings → Workspaces | `chrome://settings/workspaces` |
| Settings → Memory Tools | `chrome://settings/memoryTools` |
| Settings → DNS tab | `chrome://settings/dns` (default AdGuard Parental Control) |
| Tracker worklist | `work.md` |

## Stop a running compile

```bash
docker stop $(docker ps -q --filter ancestor=chromium-builder:trixie-slim)
```
