export function historyToHar(history) {
  const entries = (history || []).map((h) => ({
    startedDateTime: new Date(h.ts).toISOString(),
    time: h.ms || 0,
    request: {
      method: h.method,
      url: h.url,
      httpVersion: "HTTP/1.1",
      headers: Object.entries(h.reqHeaders || {}).map(([name, value]) => ({
        name,
        value: String(value),
      })),
      queryString: [],
      cookies: [],
      headersSize: -1,
      bodySize: h.reqBody ? h.reqBody.length : 0,
      postData: h.reqBody
        ? { mimeType: "application/json", text: h.reqBody }
        : undefined,
    },
    response: {
      status: h.status || 0,
      statusText: h.statusText || "",
      httpVersion: "HTTP/1.1",
      headers: Object.entries(h.resHeaders || {}).map(([name, value]) => ({
        name,
        value: String(value),
      })),
      cookies: [],
      content: {
        size: (h.resBody || "").length,
        mimeType: h.mimeType || "application/json",
        text: h.resBody || "",
      },
      redirectURL: "",
      headersSize: -1,
      bodySize: (h.resBody || "").length,
    },
    cache: {},
    timings: { send: 0, wait: h.ms || 0, receive: 0 },
  }));

  return {
    log: {
      version: "1.2",
      creator: { name: "Chromium API DevTools", version: "1.0" },
      entries,
    },
  };
}

export function harToRequests(har) {
  const entries = har?.log?.entries || [];
  return entries.map((e, i) => {
    const headers = (e.request?.headers || []).map((h) => ({
      key: h.name,
      value: h.value,
      enabled: true,
    }));
    return {
      id: "har_" + i + "_" + Date.now(),
      name: `${e.request?.method || "GET"} ${e.request?.url || ""}`.slice(0, 80),
      method: e.request?.method || "GET",
      url: e.request?.url || "",
      headers,
      params: [],
      bodyType: e.request?.postData?.text ? "json" : "none",
      body: e.request?.postData?.text || "",
      auth: { type: "none" },
    };
  });
}
