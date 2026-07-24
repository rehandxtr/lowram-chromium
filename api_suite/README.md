# LowRAM API Suite

Native **Postman-like** API Development Suite served at **`chrome://lowram-api`**.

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

## Layout

```
webui/           SPA (index.html, app.js, app.css, modules/)
handler/         Copies of WebUI controller (canonical under chromium_handlers/)
```

## Inject

```bash
./scripts/inject-api-suite.sh "$LOWRAM_SRC"
```

Also called from `ungoogled-prepare.sh` and `prepare-night-build.sh`.

## Offline test

```bash
python3 tests/test_api_suite.py
# or full packaging suite:
./scripts/test-without-compile.sh
```

## Design

See [docs/DESIGN_DECISIONS.md](../docs/DESIGN_DECISIONS.md) §10.
