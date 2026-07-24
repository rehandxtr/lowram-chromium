import { load, save, uid } from "./storage.js";
import { defaultEnvironments } from "./env.js";

export function loadState() {
  return {
    collections: load("collections", [
      {
        id: "col_demo",
        name: "Demo API",
        requests: [
          {
            id: "req_health",
            name: "Health",
            method: "GET",
            url: "{{baseUrl}}/health",
            headers: [{ key: "Accept", value: "application/json", enabled: true }],
            params: [],
            bodyType: "none",
            body: "",
            auth: { type: "none" },
          },
        ],
      },
    ]),
    environments: load("environments", defaultEnvironments()),
    activeEnvId: load("activeEnvId", "env_local"),
    history: load("history", []),
    mocks: load("mocks", [
      {
        id: "mock1",
        method: "GET",
        path: "/health",
        status: 200,
        body: '{"status":"ok"}',
      },
    ]),
  };
}

export function persist(state) {
  save("collections", state.collections);
  save("environments", state.environments);
  save("activeEnvId", state.activeEnvId);
  save("history", state.history.slice(0, 200));
  save("mocks", state.mocks);
}

export function newRequest(partial = {}) {
  return {
    id: uid("req"),
    name: partial.name || "New request",
    method: partial.method || "GET",
    url: partial.url || "{{baseUrl}}/",
    headers: partial.headers || [
      { key: "Accept", value: "application/json", enabled: true },
    ],
    params: partial.params || [],
    bodyType: partial.bodyType || "none",
    body: partial.body || "",
    auth: partial.auth || { type: "none" },
  };
}

export function newCollection(name = "New collection") {
  return { id: uid("col"), name, requests: [] };
}
