# LowRAM Settings additions

## DNS tab (`chrome://settings/dns`)

- **Default:** AdGuard Parental Control DNS-over-HTTPS  
  `https://family.adguard-dns.com/dns-query`  
  (plain DNS: `94.140.14.15` / `94.140.15.16`)
- **User can switch to:**
  - AdGuard DNS (ads/trackers only)
  - AdGuard Non-filtering
  - Cloudflare 1.1.1.1
  - Cloudflare Family
  - Quad9
  - Google Public DNS
  - System / OS default (Secure DNS off)
  - Custom DoH URL

Injected by `scripts/inject-dns-settings.sh` into the Chromium settings WebUI.
