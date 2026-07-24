# DevTools API + Toolbox

## Two surfaces

| Surface | What |
|---------|------|
| **`chrome://devtools-api`** | **Catalog** of every built-in developer tool |
| **Toolbox** (toolbar icon next to extensions) | Your **pinned** tools — one click |

### Flow
1. Open the catalog → browse/search tools (REST, JWT, WebSocket, …).
2. **Open** a tool → it is **added to Toolbox** and the workspace opens.
3. Or **+ Toolbox** to pin without opening.
4. Anywhere later: click the **Toolbox** toolbar icon → pick a pinned tool.
5. Need something not pinned? Catalog → Open → it pops into Toolbox.

## Try without compiling

```bash
cd api_suite/webui
python3 -m http.server 8765
# http://127.0.0.1:8765/          → catalog + toolbox bar
# http://127.0.0.1:8765/toolbox.html → compact popup UI
```

## Layout
```
webui/                 Catalog + tool workspaces
webui/modules/         tools_registry, toolbox, rest, jwt, …
toolbox_extension/     MV3 component → toolbar next to extensions
```

## Inject
```bash
./scripts/inject-api-suite.sh "$LOWRAM_SRC"
```

See [docs/DESIGN_DECISIONS.md](../docs/DESIGN_DECISIONS.md) §10.
