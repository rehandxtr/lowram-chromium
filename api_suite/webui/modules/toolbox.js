import { load, save } from "./storage.js";
import { getTool, TOOLS } from "./tools_registry.js";

const KEY = "toolbox_pins";
const DEFAULT_PINS = ["rest", "json", "jwt"];

/** @returns {string[]} ordered tool ids in the user's Toolbox */
export function getPins() {
  const pins = load(KEY, DEFAULT_PINS);
  // drop unknown ids
  return pins.filter((id) => getTool(id));
}

export function setPins(ids) {
  const clean = [...new Set(ids)].filter((id) => getTool(id));
  save(KEY, clean);
  // notify other views (popup / dock / catalog)
  try {
    window.dispatchEvent(new CustomEvent("toolbox-changed", { detail: { pins: clean } }));
  } catch {
    /* ignore */
  }
  // bridge to C++ prefs when running inside chrome://devtools-api
  try {
    if (window.chrome && chrome.send) {
      chrome.send("toolboxSetPins", [clean]);
    }
  } catch {
    /* not in WebUI */
  }
  // Sync to Toolbox toolbar extension (component) when chrome.storage exists
  try {
    if (window.chrome && chrome.storage && chrome.storage.local) {
      chrome.storage.local.set({ toolbox_pins: clean });
    }
  } catch {
    /* popup/extension context only, or storage not exposed to WebUI */
  }
  return clean;
}

export function isPinned(id) {
  return getPins().includes(id);
}

export function addToToolbox(id, { open = false } = {}) {
  if (!getTool(id)) return getPins();
  const pins = getPins();
  if (!pins.includes(id)) pins.push(id);
  setPins(pins);
  if (open) openTool(id);
  return pins;
}

export function removeFromToolbox(id) {
  setPins(getPins().filter((x) => x !== id));
}

export function togglePin(id) {
  if (isPinned(id)) removeFromToolbox(id);
  else addToToolbox(id);
  return isPinned(id);
}

/**
 * Open a tool. Prefer in-page navigation; fall back to full URL for popup.
 * @param {string} id
 * @param {{ mode?: 'workspace' | 'popup' | 'tab' }} opts
 */
export function openTool(id, opts = {}) {
  const tool = getTool(id);
  if (!tool) return;

  // Ensure it's in the toolbox so it "pops up" there
  addToToolbox(id);

  const mode = opts.mode || "workspace";
  const url = toolUrl(id);

  if (mode === "tab") {
    window.open(url, "_blank");
    return;
  }
  if (mode === "popup") {
    // compact popup from toolbar
    const w = 420;
    const h = 640;
    const left = Math.max(0, (screen.width - w) / 2);
    const top = Math.max(0, (screen.height - h) / 2);
    window.open(
      url + "&popup=1",
      "devtools_api_tool_" + id,
      `width=${w},height=${h},left=${left},top=${top},resizable=yes,scrollbars=yes`
    );
    return;
  }

  // In-page: hash route so catalog → tool is instant
  const u = new URL(window.location.href);
  u.searchParams.set("tool", id);
  u.searchParams.delete("view");
  history.pushState({ tool: id }, "", u.toString());
  window.dispatchEvent(new CustomEvent("open-tool", { detail: { id } }));
}

export function toolUrl(id) {
  // Works for chrome://devtools-api and local http.server
  const base = window.location.href.split("?")[0].split("#")[0];
  // If we're on toolbox.html, open main index
  const main = base.replace(/toolbox\.html$/, "index.html");
  return main + "?tool=" + encodeURIComponent(id);
}

export function pinnedTools() {
  return getPins()
    .map(getTool)
    .filter(Boolean);
}

export function allTools() {
  return TOOLS.slice();
}
