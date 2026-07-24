# Tests without compiling Chromium

```bash
# From repo root
./scripts/test-without-compile.sh

# Also smoke-test a system Chromium/Chrome with LowRAM flags (if installed)
./scripts/test-without-compile.sh --with-browser
```

## What runs

| Step | Checks |
|------|--------|
| Layout | Critical files exist |
| Shell | `bash -n` on all `scripts/*.sh` |
| Python | Adblock lists, DNS providers, Memory Tools page structure |
| Paths | No personal absolute paths in packaging files |
| Flags/policies | DoH not disabled, metrics off, low-RAM GN args |
| Inject dry-run | If `$LOWRAM_SRC` or `~/chromium-lowram-build/src` exists |
| Browser (optional) | Headless launch with LowRAM flags |

## What still needs a full build

- Built-in adblock C++ throttle at runtime  
- Settings DNS / Memory Tools pages in a live browser  
- Tab hibernation + live per-tab stats handlers  
