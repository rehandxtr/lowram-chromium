import { loadState, persist, newRequest, newCollection } from "./modules/collections.js";
import { applyEnv } from "./modules/env.js";
import { sendRest } from "./modules/rest.js";
import { prettyJson, minifyJson, validateJson } from "./modules/json_tools.js";
import { decodeJwt } from "./modules/jwt.js";
import { historyToHar, harToRequests } from "./modules/har.js";

const state = loadState();
let currentRequest = null;
let lastResult = null;
let ws = null;
let sse = null;

const $ = (id) => document.getElementById(id);

function activeEnv() {
  return state.environments.find((e) => e.id === state.activeEnvId) || null;
}

function renderEnvs() {
  const sel = $("activeEnv");
  const list = $("envList");
  sel.innerHTML = "";
  list.innerHTML = "";
  for (const e of state.environments) {
    const o = document.createElement("option");
    o.value = e.id;
    o.textContent = e.name;
    if (e.id === state.activeEnvId) o.selected = true;
    sel.appendChild(o);
    const div = document.createElement("div");
    div.className = "tree-item";
    div.textContent = e.name + (e.id === state.activeEnvId ? " ●" : "");
    div.onclick = () => {
      state.activeEnvId = e.id;
      persist(state);
      renderEnvs();
    };
    list.appendChild(div);
  }
}

function renderCollections() {
  const root = $("collectionsTree");
  root.innerHTML = "";
  for (const col of state.collections) {
    const h = document.createElement("div");
    h.className = "tree-item";
    h.innerHTML = `<strong>📁 ${escapeHtml(col.name)}</strong>`;
    root.appendChild(h);
    for (const req of col.requests) {
      const item = document.createElement("div");
      item.className = "tree-item";
      const m = (req.method || "GET").toLowerCase();
      const cls = m === "delete" ? "del" : m;
      item.innerHTML = `<span class="badge ${cls}">${escapeHtml(req.method)}</span> ${escapeHtml(req.name)}`;
      item.onclick = () => loadRequest(req);
      root.appendChild(item);
    }
  }
}

function escapeHtml(s) {
  return String(s)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

function loadRequest(req) {
  currentRequest = req;
  $("method").value = req.method || "GET";
  $("url").value = req.url || "";
  fillKv($("headersTable"), req.headers || []);
  fillKv($("paramsTable"), req.params || []);
  $("bodyType").value = req.bodyType || "none";
  $("bodyEditor").value = req.body || "";
  $("authType").value = (req.auth && req.auth.type) || "none";
  renderAuthFields();
  switchView("rest");
}

function fillKv(table, rows) {
  const tb = table.querySelector("tbody");
  tb.innerHTML = "";
  for (const r of rows) addKvRow(table, r.key, r.value, r.enabled !== false);
  if (!rows.length) addKvRow(table, "", "", true);
}

function readKv(table) {
  const rows = [];
  table.querySelectorAll("tbody tr").forEach((tr) => {
    const inputs = tr.querySelectorAll("input");
    const en = tr.querySelector('input[type="checkbox"]');
    rows.push({
      enabled: en ? en.checked : true,
      key: inputs[1]?.value || "",
      value: inputs[2]?.value || "",
    });
  });
  return rows;
}

function addKvRow(table, key = "", value = "", enabled = true) {
  const tb = table.querySelector("tbody");
  const tr = document.createElement("tr");
  tr.innerHTML = `
    <td><input type="checkbox" ${enabled ? "checked" : ""}></td>
    <td><input placeholder="Key" value="${escapeHtml(key)}"></td>
    <td><input placeholder="Value" value="${escapeHtml(value)}"></td>
    <td><button class="btn danger" type="button">×</button></td>`;
  // fix structure - checkbox in own cell messes columns - redo
  tr.innerHTML = `
    <td style="width:28px"><input type="checkbox" ${enabled ? "checked" : ""} title="enabled"></td>
    <td><input placeholder="Key" value="${escapeHtml(key)}"></td>
    <td><input placeholder="Value" value="${escapeHtml(value)}"></td>
    <td style="width:36px"><button class="btn danger" type="button">×</button></td>`;
  tr.querySelector("button").onclick = () => tr.remove();
  tb.appendChild(tr);
}

function renderAuthFields() {
  const type = $("authType").value;
  const box = $("authFields");
  if (type === "bearer") {
    box.innerHTML = `<input id="authToken" placeholder="token / {{token}}" style="width:100%">`;
    if (currentRequest?.auth?.token) $("authToken").value = currentRequest.auth.token;
  } else if (type === "basic") {
    box.innerHTML = `<input id="authUser" placeholder="username" style="width:100%;margin-bottom:6px">
      <input id="authPass" placeholder="password" type="password" style="width:100%">`;
  } else if (type === "apikey") {
    box.innerHTML = `<input id="authKey" placeholder="Header name e.g. X-API-Key" style="width:100%;margin-bottom:6px">
      <input id="authKeyVal" placeholder="value" style="width:100%">`;
  } else if (type === "oauth2") {
    box.innerHTML = `<p class="help">Use the OAuth panel under Tools to obtain a token, then paste as Bearer.</p>
      <input id="authToken" placeholder="access_token" style="width:100%">`;
  } else {
    box.innerHTML = "";
  }
}

function gatherAuth() {
  const type = $("authType").value;
  if (type === "bearer" || type === "oauth2") {
    return { type: "bearer", token: $("authToken")?.value || "" };
  }
  if (type === "basic") {
    return {
      type: "basic",
      username: $("authUser")?.value || "",
      password: $("authPass")?.value || "",
    };
  }
  if (type === "apikey") {
    return {
      type: "apikey",
      key: $("authKey")?.value || "X-API-Key",
      value: $("authKeyVal")?.value || "",
    };
  }
  return { type: "none" };
}

function switchView(name) {
  document.querySelectorAll(".view").forEach((v) => v.classList.add("hidden"));
  const el = document.getElementById("view-" + name);
  if (el) el.classList.remove("hidden");
  document.querySelectorAll("#mainNav button").forEach((b) => {
    b.classList.toggle("active", b.dataset.view === name);
  });
  // hide REST url bar for some views
  $("restUrlRow").style.display =
    name === "rest" || name === "history" ? "flex" : name === "graphql" ? "none" : "none";
  if (name === "rest") $("restUrlRow").style.display = "flex";
}

function setupTabs() {
  document.querySelectorAll(".panel-tabs").forEach((tabs) => {
    tabs.querySelectorAll("button").forEach((btn) => {
      btn.addEventListener("click", () => {
        tabs.querySelectorAll("button").forEach((b) => b.classList.remove("active"));
        btn.classList.add("active");
        const panel = tabs.parentElement;
        panel.querySelectorAll("[data-pane]").forEach((p) => {
          p.classList.toggle("hidden", p.dataset.pane !== btn.dataset.tab);
        });
      });
    });
  });
}

async function doSend(opts = {}) {
  const method = opts.method || $("method").value;
  const url = opts.url || $("url").value;
  $("metaStatus").textContent = "Sending…";
  $("metaStatus").className = "";
  try {
    const result = await sendRest({
      method,
      url,
      headers: readKv($("headersTable")),
      params: readKv($("paramsTable")),
      bodyType: $("bodyType").value,
      body: $("bodyEditor").value,
      auth: gatherAuth(),
      env: activeEnv(),
      mocks: state.mocks,
    });
    lastResult = result;
    $("responseBody").textContent = result.body;
    $("responseHeaders").textContent = JSON.stringify(result.headers, null, 2);
    $("responseTimeline").textContent = [
      `URL: ${result.url}`,
      `Method: ${result.method}`,
      `Status: ${result.status} ${result.statusText}`,
      `Time: ${result.ms} ms`,
      `Size: ${result.size ?? result.body.length} bytes`,
      result.mocked ? "Source: MOCK" : "Source: network",
    ].join("\n");
    $("metaStatus").textContent = `${result.status} ${result.statusText}`;
    $("metaStatus").className = result.ok ? "ok" : "err";
    $("metaTime").textContent = result.ms + " ms";
    $("metaSize").textContent = (result.size ?? result.body.length) + " B";

    state.history.unshift({
      ts: Date.now(),
      method: result.method,
      url: result.url,
      status: result.status,
      statusText: result.statusText,
      ms: result.ms,
      reqHeaders: result.reqHeaders,
      reqBody: result.reqBody,
      resHeaders: result.headers,
      resBody: result.body,
      mimeType: result.mimeType,
    });
    persist(state);
    renderHistory();
  } catch (e) {
    $("metaStatus").textContent = "Error";
    $("metaStatus").className = "err";
    $("responseBody").textContent = String(e.message || e);
  }
}

function renderHistory() {
  const tb = $("historyTable").querySelector("tbody");
  tb.innerHTML = "";
  for (const h of state.history.slice(0, 100)) {
    const tr = document.createElement("tr");
    tr.innerHTML = `<td>${new Date(h.ts).toLocaleString()}</td>
      <td><span class="badge ${(h.method || "").toLowerCase()}">${escapeHtml(h.method)}</span></td>
      <td style="max-width:360px;overflow:hidden;text-overflow:ellipsis">${escapeHtml(h.url)}</td>
      <td>${h.status ?? ""}</td><td>${h.ms ?? ""}</td>
      <td><button class="btn" type="button">Load</button></td>`;
    tr.querySelector("button").onclick = () => {
      $("method").value = h.method;
      $("url").value = h.url;
      switchView("rest");
    };
    tb.appendChild(tr);
  }
}

function renderMocks() {
  const tb = $("mockTable").querySelector("tbody");
  tb.innerHTML = "";
  for (const m of state.mocks) {
    const tr = document.createElement("tr");
    tr.innerHTML = `<td><input value="${escapeHtml(m.method)}" style="width:80px"></td>
      <td><input value="${escapeHtml(m.path)}"></td>
      <td><input value="${escapeHtml(m.status)}" style="width:60px"></td>
      <td><input value="${escapeHtml(m.body)}"></td>
      <td><button class="btn danger" type="button">×</button></td>`;
    tr.querySelector("button").onclick = () => {
      state.mocks = state.mocks.filter((x) => x.id !== m.id);
      persist(state);
      renderMocks();
    };
    tr.dataset.id = m.id;
    tb.appendChild(tr);
  }
}

function readMocksFromTable() {
  const rows = [];
  $("mockTable").querySelectorAll("tbody tr").forEach((tr) => {
    const inputs = tr.querySelectorAll("input");
    rows.push({
      id: tr.dataset.id || "mock_" + Math.random().toString(36).slice(2),
      method: inputs[0].value || "GET",
      path: inputs[1].value || "/",
      status: Number(inputs[2].value) || 200,
      body: inputs[3].value || "",
    });
  });
  return rows;
}

// ---- Wire UI ----
function init() {
  setupTabs();
  renderEnvs();
  renderCollections();
  renderHistory();
  renderMocks();
  fillKv($("headersTable"), [
    { key: "Accept", value: "application/json", enabled: true },
  ]);
  fillKv($("paramsTable"), []);
  renderAuthFields();

  $("mainNav").onclick = (e) => {
    const b = e.target.closest("button[data-view]");
    if (b) switchView(b.dataset.view);
  };

  $("btnAddParam").onclick = () => addKvRow($("paramsTable"));
  $("btnAddHeader").onclick = () => addKvRow($("headersTable"));
  $("authType").onchange = renderAuthFields;
  $("activeEnv").onchange = () => {
    state.activeEnvId = $("activeEnv").value;
    persist(state);
    renderEnvs();
  };

  $("btnSend").onclick = () => doSend();
  $("btnReplay").onclick = () => {
    if (lastResult) {
      $("method").value = lastResult.method;
      $("url").value = lastResult.url;
    }
    doSend();
  };
  $("btnSave").onclick = () => {
    const req = newRequest({
      name: prompt("Request name", currentRequest?.name || "Request") || "Request",
      method: $("method").value,
      url: $("url").value,
      headers: readKv($("headersTable")),
      params: readKv($("paramsTable")),
      bodyType: $("bodyType").value,
      body: $("bodyEditor").value,
      auth: gatherAuth(),
    });
    if (!state.collections.length) state.collections.push(newCollection("My collection"));
    state.collections[0].requests.push(req);
    persist(state);
    renderCollections();
    currentRequest = req;
  };

  $("btnNewCollection").onclick = () => {
    const name = prompt("Collection name", "New collection");
    if (!name) return;
    state.collections.push(newCollection(name));
    persist(state);
    renderCollections();
  };
  $("btnNewRequest").onclick = () => {
    if (!state.collections.length) state.collections.push(newCollection("My collection"));
    const req = newRequest();
    state.collections[0].requests.push(req);
    persist(state);
    renderCollections();
    loadRequest(req);
  };
  $("btnNewEnv").onclick = () => {
    const name = prompt("Environment name", "Dev");
    if (!name) return;
    const id = "env_" + Math.random().toString(36).slice(2, 8);
    state.environments.push({ id, name, variables: { baseUrl: "", token: "" } });
    state.activeEnvId = id;
    persist(state);
    renderEnvs();
  };

  // GraphQL
  $("btnGqlSend").onclick = async () => {
    const url = applyEnv($("gqlUrl").value, activeEnv());
    const query = $("gqlQuery").value;
    let variables = {};
    try {
      variables = $("gqlVars").value.trim() ? JSON.parse($("gqlVars").value) : {};
    } catch (e) {
      $("gqlResult").textContent = "Invalid variables JSON: " + e.message;
      return;
    }
    try {
      const res = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify({ query, variables }),
      });
      const text = await res.text();
      try {
        $("gqlResult").textContent = JSON.stringify(JSON.parse(text), null, 2);
      } catch {
        $("gqlResult").textContent = text;
      }
    } catch (e) {
      $("gqlResult").textContent = String(e);
    }
  };
  $("btnGqlIntrospect").onclick = () => {
    $("gqlQuery").value = `query IntrospectionQuery {
  __schema {
    queryType { name }
    mutationType { name }
    types { name kind }
  }
}`;
    $("btnGqlSend").click();
  };

  // gRPC-Web
  $("btnGrpcSend").onclick = async () => {
    const url = applyEnv($("grpcUrl").value, activeEnv());
    try {
      const res = await fetch(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
          "X-Grpc-Web": "1",
        },
        body: $("grpcBody").value || "{}",
      });
      $("grpcResult").textContent = await res.text();
    } catch (e) {
      $("grpcResult").textContent = String(e);
    }
  };

  // WebSocket
  $("btnWsConnect").onclick = () => {
    const url = applyEnv($("wsUrl").value, activeEnv());
    if (ws) ws.close();
    const log = $("wsLog");
    log.innerHTML = "";
    const line = (t, c) => {
      const d = document.createElement("div");
      d.className = "log-line";
      d.style.color = c || "var(--text)";
      d.textContent = t;
      log.appendChild(d);
      log.scrollTop = log.scrollHeight;
    };
    try {
      ws = new WebSocket(url);
      line("→ connecting " + url, "var(--muted)");
      ws.onopen = () => line("✓ open", "var(--accent2)");
      ws.onmessage = (ev) => line("← " + ev.data);
      ws.onerror = () => line("✗ error", "var(--danger)");
      ws.onclose = () => line("· closed", "var(--muted)");
    } catch (e) {
      line(String(e), "var(--danger)");
    }
  };
  $("btnWsSend").onclick = () => {
    if (ws && ws.readyState === WebSocket.OPEN) ws.send($("wsMsg").value);
  };
  $("btnWsClose").onclick = () => {
    if (ws) ws.close();
  };

  // SSE
  $("btnSseStart").onclick = () => {
    if (sse) sse.close();
    const url = applyEnv($("sseUrl").value, activeEnv());
    const log = $("sseLog");
    log.innerHTML = "";
    const line = (t) => {
      const d = document.createElement("div");
      d.className = "log-line";
      d.textContent = t;
      log.appendChild(d);
      log.scrollTop = log.scrollHeight;
    };
    sse = new EventSource(url);
    line("→ listening " + url);
    sse.onmessage = (ev) => line("data: " + ev.data);
    sse.onerror = () => line("✗ SSE error / closed");
  };
  $("btnSseStop").onclick = () => {
    if (sse) sse.close();
  };

  // Mocks
  $("btnAddMock").onclick = () => {
    state.mocks.push({
      id: "mock_" + Math.random().toString(36).slice(2),
      method: "GET",
      path: "/new",
      status: 200,
      body: "{}",
    });
    persist(state);
    renderMocks();
  };
  $("btnSaveMocks").onclick = () => {
    state.mocks = readMocksFromTable();
    persist(state);
    alert("Mocks saved. Use URL mock://localhost/path or matching path with mock interceptor.");
  };

  // Tools
  $("btnJsonPretty").onclick = () => {
    try {
      $("jsonOut").textContent = prettyJson($("jsonIn").value);
    } catch (e) {
      $("jsonOut").textContent = "Error: " + e.message;
    }
  };
  $("btnJsonMin").onclick = () => {
    try {
      $("jsonOut").textContent = minifyJson($("jsonIn").value);
    } catch (e) {
      $("jsonOut").textContent = "Error: " + e.message;
    }
  };
  $("btnJsonValidate").onclick = () => {
    try {
      validateJson($("jsonIn").value);
      $("jsonOut").textContent = "✓ Valid JSON";
    } catch (e) {
      $("jsonOut").textContent = "✗ " + e.message;
    }
  };
  $("btnJwtDecode").onclick = () => {
    try {
      $("jwtOut").textContent = JSON.stringify(decodeJwt($("jwtIn").value), null, 2);
    } catch (e) {
      $("jwtOut").textContent = "Error: " + e.message;
    }
  };
  $("btnOauthAuth").onclick = () => {
    const u = new URL($("oauthAuthUrl").value);
    u.searchParams.set("response_type", "code");
    u.searchParams.set("client_id", $("oauthClientId").value);
    u.searchParams.set("redirect_uri", $("oauthRedirect").value);
    u.searchParams.set("scope", $("oauthScope").value);
    u.searchParams.set("state", Math.random().toString(36).slice(2));
    window.open(u.toString(), "_blank");
    $("oauthOut").textContent = "Opened: " + u.toString();
  };
  $("btnOauthExchange").onclick = async () => {
    try {
      const body = new URLSearchParams({
        grant_type: "authorization_code",
        code: $("oauthCode").value,
        redirect_uri: $("oauthRedirect").value,
        client_id: $("oauthClientId").value,
      });
      const res = await fetch($("oauthTokenUrl").value, {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body,
      });
      $("oauthOut").textContent = await res.text();
    } catch (e) {
      $("oauthOut").textContent = String(e);
    }
  };

  // HAR
  $("btnHarExport").onclick = () => {
    const har = historyToHar(state.history);
    $("harOut").textContent = JSON.stringify(har, null, 2);
    const blob = new Blob([JSON.stringify(har, null, 2)], {
      type: "application/json",
    });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = "devtools-api-history.har";
    a.click();
  };
  $("btnHarImport").onclick = async () => {
    const f = $("harFile").files?.[0];
    if (!f) {
      alert("Choose a .har file first");
      return;
    }
    const text = await f.text();
    try {
      const har = JSON.parse(text);
      const reqs = harToRequests(har);
      if (!state.collections.length) state.collections.push(newCollection("HAR import"));
      const col = newCollection("HAR " + f.name);
      col.requests = reqs;
      state.collections.push(col);
      persist(state);
      renderCollections();
      $("harOut").textContent = `Imported ${reqs.length} request(s) into collection “${col.name}”.`;
    } catch (e) {
      $("harOut").textContent = "Import failed: " + e.message;
    }
  };

  $("btnClearHistory").onclick = () => {
    state.history = [];
    persist(state);
    renderHistory();
  };

  // Keyboard
  document.addEventListener("keydown", (e) => {
    if ((e.ctrlKey || e.metaKey) && e.key === "Enter") {
      e.preventDefault();
      if (!$("view-rest").classList.contains("hidden")) doSend();
    }
  });
}

init();
