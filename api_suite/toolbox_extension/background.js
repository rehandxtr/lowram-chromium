// Keep default pins warm; catalog page can write chrome.storage.local.toolbox_pins
chrome.runtime.onInstalled.addListener(() => {
  chrome.storage.local.get(["toolbox_pins"], (data) => {
    if (!Array.isArray(data.toolbox_pins)) {
      chrome.storage.local.set({ toolbox_pins: ["rest", "json", "jwt"] });
    }
  });
});

// Open catalog when icon is middle-clicked / command
chrome.action.onClicked.addListener(() => {
  // With default_popup this rarely fires; reserved for future.
  chrome.tabs.create({ url: "chrome://devtools-api/" });
});
