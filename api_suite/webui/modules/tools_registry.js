/**
 * Built-in developer tools available on chrome://devtools-api.
 * Catalog is the source of truth; Toolbox only stores pinned ids.
 */
export const TOOLS = [
  {
    id: "rest",
    name: "REST Client",
    short: "REST",
    category: "Network",
    icon: "⇢",
    description: "Send HTTP requests with params, headers, body, auth, and replay.",
    keywords: ["http", "fetch", "api", "postman"],
  },
  {
    id: "graphql",
    name: "GraphQL",
    short: "GQL",
    category: "Network",
    icon: "◈",
    description: "Run GraphQL queries, variables, and schema introspection.",
    keywords: ["gql", "query", "mutation"],
  },
  {
    id: "grpc",
    name: "gRPC-Web",
    short: "gRPC",
    category: "Network",
    icon: "⚡",
    description: "Invoke gRPC-Web / JSON-transcoded gateways from the browser.",
    keywords: ["grpc", "protobuf", "rpc"],
  },
  {
    id: "ws",
    name: "WebSocket",
    short: "WS",
    category: "Network",
    icon: "⇄",
    description: "Connect to WebSocket endpoints and exchange messages live.",
    keywords: ["websocket", "socket", "realtime"],
  },
  {
    id: "sse",
    name: "Server-Sent Events",
    short: "SSE",
    category: "Network",
    icon: "📡",
    description: "Monitor EventSource / SSE streams.",
    keywords: ["sse", "events", "stream"],
  },
  {
    id: "mock",
    name: "API Mock",
    short: "Mock",
    category: "Network",
    icon: "◼",
    description: "Define mock routes and intercept requests without a backend.",
    keywords: ["mock", "stub", "fake"],
  },
  {
    id: "json",
    name: "JSON Tools",
    short: "JSON",
    category: "Data",
    icon: "{ }",
    description: "Pretty-print, minify, and validate JSON.",
    keywords: ["json", "format", "pretty"],
  },
  {
    id: "jwt",
    name: "JWT Decoder",
    short: "JWT",
    category: "Security",
    icon: "🔑",
    description: "Decode JWT header and payload (display only).",
    keywords: ["jwt", "token", "auth"],
  },
  {
    id: "oauth",
    name: "OAuth 2.0 Helper",
    short: "OAuth",
    category: "Security",
    icon: "🔐",
    description: "Build authorize URLs and exchange codes (CORS permitting).",
    keywords: ["oauth", "oidc", "login"],
  },
  {
    id: "har",
    name: "HAR Import / Export",
    short: "HAR",
    category: "Data",
    icon: "📦",
    description: "Import DevTools HAR files or export request history.",
    keywords: ["har", "export", "import"],
  },
  {
    id: "history",
    name: "Request History",
    short: "History",
    category: "Data",
    icon: "◷",
    description: "Browse and reload recent API requests.",
    keywords: ["history", "log", "replay"],
  },
  {
    id: "collections",
    name: "Collections & Envs",
    short: "Collections",
    category: "Workspace",
    icon: "📁",
    description: "Manage request collections and environment variables.",
    keywords: ["collection", "environment", "variables"],
  },
];

export function getTool(id) {
  return TOOLS.find((t) => t.id === id) || null;
}

export function searchTools(q) {
  const s = String(q || "")
    .trim()
    .toLowerCase();
  if (!s) return TOOLS.slice();
  return TOOLS.filter((t) => {
    const blob = [t.name, t.short, t.category, t.description, ...(t.keywords || [])]
      .join(" ")
      .toLowerCase();
    return blob.includes(s);
  });
}

export function categories() {
  return [...new Set(TOOLS.map((t) => t.category))];
}
