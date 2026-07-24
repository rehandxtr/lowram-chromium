/** Resolve mock://host/path or path-only against mock table */
export function matchMock(mocks, method, urlStr) {
  let path = urlStr;
  try {
    if (urlStr.startsWith("mock://") || urlStr.startsWith("http")) {
      const u = new URL(urlStr.replace(/^mock:\/\//, "http://"));
      path = u.pathname + u.search;
    }
  } catch {
    /* use raw */
  }
  const m = (mocks || []).find(
    (x) =>
      String(x.method).toUpperCase() === String(method).toUpperCase() &&
      (path === x.path || path.startsWith(x.path))
  );
  return m || null;
}
