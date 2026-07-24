# Built-in adblock (not an extension)

LowRAM Chromium ships a **native** network blocker:

- `URLLoaderThrottle` cancels matching requests with `ERR_BLOCKED_BY_CLIENT`
- Rules from EasyList + EasyPrivacy + Peter Lowe + curated extras
- ~105k host rules + path keywords
- Lists live at `<chrome_dir>/adblock/bundled_domains.txt`

This is **not** uBlock Origin / not Web Store. It is compiled into `chrome`.

## Refresh lists

```bash
# re-download & extract (maintainers)
curl -fsSL -o /tmp/easylist.txt https://easylist.to/easylist/easylist.txt
# then re-run extract logic or scripts as needed
./scripts/ship-adblock-lists.sh /path/to/out/Default
```

## Disable (if ever needed)

Pref: `lowram.adblock.enabled` (default true) — UI toggle can be added later.
