# Memory strategy

Target: usable browsing on **2–8 GB RAM** machines without thrashing.

## Process model

Chromium’s multi-process model is the main RAM cost (one renderer per site/tab + GPU + utility).

| Flag / setting | Effect |
|----------------|--------|
| `--renderer-process-limit=3` | Hard cap on renderers |
| `--process-per-site` | Merge same-site tabs into one process |
| `--enable-low-end-device-mode` | Android-like low memory heuristics on desktop |
| Memory Saver | Discard background tabs |
| Site Isolation off (optional) | Big savings, **weaker security** |

## Caches

- Disk cache: 64 MB default in flags
- Media cache: 32 MB
- Decoded images: reduced via low-end mode + patch intents

## Build-time

- `symbol_level = 0` — smaller binary, less mapped debug
- Feature GN flags off — less code resident
- `use_thin_lto = false` on 8 GB build machines (link OOM risk)

## Measuring

```bash
./scripts/measure-memory.sh chromium
# open 5 tabs, sample again
```

Compare against stock with the same sites.

## Trade-offs

| Win | Cost |
|-----|------|
| Fewer processes | One hang can take multiple tabs |
| Tab discard | Reload latency |
| Low-end image path | Slightly worse image quality |
| No site isolation | Cross-site attack surface larger |
| No BFCache | Slower back/forward |

For untrusted browsing on a low-RAM PC, prefer **fewer tabs** over disabling site isolation.
