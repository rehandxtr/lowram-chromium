import { applyEnv } from "./env.js";
import { matchMock } from "./mock.js";

function kvToObject(rows) {
  const o = {};
  for (const r of rows || []) {
    if (!r.enabled || !r.key) continue;
    o[r.key] = r.value ?? "";
  }
  return o;
}

export async function sendRest({
  method,
  url,
  headers = [],
  params = [],
  bodyType,
  body,
  auth,
  env,
  mocks,
}) {
  let finalUrl = applyEnv(url, env);
  const u = new URL(finalUrl, "http://localhost");
  for (const p of params || []) {
    if (p.enabled && p.key) u.searchParams.set(p.key, applyEnv(p.value, env));
  }
  // If original had absolute url, rebuild
  if (/^https?:\/\//i.test(finalUrl) || finalUrl.startsWith("mock://")) {
    const base = finalUrl.split("?")[0];
    finalUrl = base + (u.search || "");
  } else {
    finalUrl = u.pathname + u.search;
  }

  const hdrs = kvToObject(
    (headers || []).map((h) => ({
      ...h,
      value: applyEnv(h.value, env),
    }))
  );

  // Auth
  const a = auth || { type: "none" };
  if (a.type === "bearer" && a.token) {
    hdrs["Authorization"] = "Bearer " + applyEnv(a.token, env);
  } else if (a.type === "basic" && a.username != null) {
    hdrs["Authorization"] =
      "Basic " + btoa(applyEnv(a.username, env) + ":" + applyEnv(a.password || "", env));
  } else if (a.type === "apikey" && a.key) {
    hdrs[a.key] = applyEnv(a.value || "", env);
  }

  let bodyText;
  if (bodyType === "json" || bodyType === "raw") {
    bodyText = applyEnv(body || "", env);
    if (bodyType === "json" && !hdrs["Content-Type"]) {
      hdrs["Content-Type"] = "application/json";
    }
  } else if (bodyType === "form") {
    bodyText = applyEnv(body || "", env);
    if (!hdrs["Content-Type"]) {
      hdrs["Content-Type"] = "application/x-www-form-urlencoded";
    }
  }

  // Mock intercept
  const mock = matchMock(mocks, method, finalUrl);
  if (mock || finalUrl.startsWith("mock://")) {
    const m = mock || matchMock(mocks, method, finalUrl.replace(/^mock:\/\//, "/"));
    const t0 = performance.now();
    await new Promise((r) => setTimeout(r, 20));
    const ms = Math.round(performance.now() - t0);
    return {
      ok: true,
      mocked: true,
      status: m ? Number(m.status) || 200 : 404,
      statusText: m ? "OK (mock)" : "Not Found (mock)",
      headers: { "content-type": "application/json", "x-lowram-mock": "1" },
      body: m ? m.body : '{"error":"no mock route"}',
      ms,
      url: finalUrl,
      method,
      reqHeaders: hdrs,
      reqBody: bodyText || "",
    };
  }

  const t0 = performance.now();
  const init = { method, headers: hdrs };
  if (bodyText && !["GET", "HEAD"].includes(method.toUpperCase())) {
    init.body = bodyText;
  }
  const res = await fetch(finalUrl, init);
  const buf = await res.arrayBuffer();
  const ms = Math.round(performance.now() - t0);
  const decoder = new TextDecoder("utf-8");
  let text = decoder.decode(buf);
  const resHeaders = {};
  res.headers.forEach((v, k) => {
    resHeaders[k] = v;
  });
  // pretty json if possible
  try {
    text = JSON.stringify(JSON.parse(text), null, 2);
  } catch {
    /* keep */
  }
  return {
    ok: res.ok,
    mocked: false,
    status: res.status,
    statusText: res.statusText,
    headers: resHeaders,
    body: text,
    ms,
    size: buf.byteLength,
    url: finalUrl,
    method,
    reqHeaders: hdrs,
    reqBody: bodyText || "",
    mimeType: res.headers.get("content-type") || "",
  };
}
