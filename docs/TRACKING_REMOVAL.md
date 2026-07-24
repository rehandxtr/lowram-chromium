# Tracking removal (ungoogled-chromium based)

We ship **ungoogled-chromium** as the privacy core (version in `../ungoogled-chromium/chromium_version.txt`).

## Pipeline

1. **pruning.list** — delete prebuilt blobs tied to Google services  
2. **patches/** — code changes removing Google integration  
3. **domain_substitution.list** — rewrite Google host strings in source so phone-home URLs break/compile out  
4. **flags.gn** — empty API keys, `safe_browsing_mode=0`, `enable_reporting=false`, etc.  
5. **LowRAM policies/flags** — runtime: no metrics, no sync, kill Topics/Fledge, etc.

## Categories

| Layer | Mechanism |
|-------|-----------|
| Build | ungoogled patches + domain sub + GN flags |
| Runtime | `flags/privacy.flags` + `flags/lowram.flags` |
| Enterprise | `config/policies-lowram.json` |

## Website trackers

Still use **uBlock Origin**. This project strips **browser-level** Google dependency, not every ad network on the web.

## Credits

[ungoogled-software/ungoogled-chromium](https://github.com/ungoogled-software/ungoogled-chromium)  
[ungoogled-chromium-portablelinux](https://github.com/ungoogled-software/ungoogled-chromium-portablelinux)
