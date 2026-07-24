export function prettyJson(text) {
  const obj = JSON.parse(text);
  return JSON.stringify(obj, null, 2);
}

export function minifyJson(text) {
  const obj = JSON.parse(text);
  return JSON.stringify(obj);
}

export function validateJson(text) {
  JSON.parse(text);
  return true;
}
