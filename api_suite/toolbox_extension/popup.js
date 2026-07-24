// Built-in tool list (mirrors tools_registry.js; keep in sync)
const TOOLS = [
  { id: "rest", name: "REST Client", short: "REST", category: "Network", icon: "⇢" },
  { id: "graphql", name: "GraphQL", short: "GQL", category: "Network", icon: "◈" },
  { id: "grpc", name: "gRPC-Web", short: "gRPC", category: "Network", icon: "⚡" },
  { id: "ws", name: "WebSocket", short: "WS", category: "Network", icon: "⇄" },
  { id: "sse", name: "Server-Sent Events", short: "SSE", category: "Network", icon: "📡" },
  { id: "mock", name: "API Mock", short: "Mock", category: "Network", icon: "◼" },
  { id: "json", name: "JSON Tools", short: "JSON", category: "Data", icon: "{ }" },
  { id: "jwt", name: "JWT Decoder", short: "JWT", category: "Security", icon: "🔑" },
  { id: "oauth", name: "OAuth 2.0 Helper", short: "OAuth", category: "Security", icon: "🔐" },
  { id: "har", name: "HAR Import / Export", short: "HAR", category: "Data", icon: "📦" },
  { id: "history", name: "Request History", short: "History", category: "Data", icon: "◷" },
  { id: "collections", name: "Collections & Envs", short: "Collections", category: "Workspace", icon: "📁" },
];

const DEFAULT_PINS = ["rest", "json", "jwt"];
const CATALOG = "chrome://devtools-api/";

function getTool(id) {
  return TOOLS.find((t) => t.id === id);
}

async function loadPins() {
  try {
    const data = await chrome.storage.local.get(["toolbox_pins"]);
    if (Array.isArray(data.toolbox_pins) && data.toolbox_pins.length) {
      return data.toolbox_pins.filter((id) => getTool(id));
    }
  } catch (_) {}
  return DEFAULT_PINS.slice();
}

function render(pins) {
  const list = document.getElementById("list");
  list.innerHTML = "";
  if (!pins.length) {
    list.innerHTML =
      '<div class="empty">Toolbox empty.<br>Open the catalog and pin tools — they show up here.</div>';
    return;
  }
  for (const id of pins) {
    const t = getTool(id);
    if (!t) continue;
    const row = document.createElement("div");
    row.className = "row";
    row.innerHTML = `<div class="ic">${t.icon}</div>
      <div class="meta"><b>${t.name}</b><span>${t.category}</span></div>`;
    row.onclick = () => {
      chrome.tabs.create({ url: CATALOG + "?tool=" + encodeURIComponent(id) });
      window.close();
    };
    list.appendChild(row);
  }
}

document.getElementById("btnAll").onclick = () => {
  chrome.tabs.create({ url: CATALOG });
  window.close();
};

// Listen for pin updates from the catalog page via storage
chrome.storage.onChanged.addListener((changes, area) => {
  if (area === "local" && changes.toolbox_pins) {
    render(changes.toolbox_pins.newValue || []);
  }
});

loadPins().then(render);
