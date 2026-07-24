# API DevTools

Native Postman-like API client served at **`chrome://devtools-api`** (DevTools family URL).

> Not `chrome://lowram-api` — that host was dropped in favor of a DevTools-style address.

## Open (after LowRAM Chromium build)

```
chrome://devtools-api
```

Also listed under Settings → **API DevTools**, and on `chrome://chrome-urls` when inject succeeds.

## Try without compiling

```bash
cd api_suite/webui
python3 -m http.server 8765
# open http://127.0.0.1:8765/
```

## Features (v1)

| Area | Support |
|------|---------|
| REST | Methods, params, headers, body, auth, replay |
| GraphQL | Query + variables + introspection |
| gRPC | gRPC-Web (raw gRPC is a browser limitation) |
| WebSocket | Connect / send / log |
| SSE | EventSource monitor |
| Collections | Nested requests, save / load |
| Environments | `{{variable}}` substitution |
| Mock server | Path+method table; `mock://` intercept |
| JSON | Pretty / minify / validate |
| JWT | Decode (display only; no verify) |
| OAuth 2.0 | Authorize URL + code exchange helper |
| History | Last 200 requests |
| HAR | Import to collection / export history |

## Inject

```bash
./scripts/inject-api-suite.sh "$LOWRAM_SRC"
```

## Residual

Embedding as an **F12 DevTools panel** (inside the inspector dock) is v2 — requires `devtools-frontend` module work. v1 is the first-party `chrome://devtools-api` page in the same family as other developer internals.

See [docs/DESIGN_DECISIONS.md](../docs/DESIGN_DECISIONS.md) §10.
