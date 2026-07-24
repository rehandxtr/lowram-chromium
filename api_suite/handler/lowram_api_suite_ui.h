// Copyright 2026 LowRAM Chromium contributors
// chrome://devtools-api — native API client (DevTools family).

#ifndef CHROME_BROWSER_UI_WEBUI_LOWRAM_API_SUITE_LOWRAM_API_SUITE_UI_H_
#define CHROME_BROWSER_UI_WEBUI_LOWRAM_API_SUITE_LOWRAM_API_SUITE_UI_H_

#include "content/public/browser/web_ui_controller.h"
#include "content/public/browser/webui_config.h"
#include "content/public/common/url_constants.h"

namespace content {
class WebUI;
}

// Lives in the DevTools chrome:// family (not a LowRAM-branded host).
inline constexpr char kChromeUIDevToolsApiHost[] = "devtools-api";
inline constexpr char kChromeUIDevToolsApiURL[] = "chrome://devtools-api/";

// Back-compat aliases (older injects / docs).
inline constexpr char kChromeUILowramApiHost[] = "devtools-api";
inline constexpr char kChromeUILowramApiURL[] = "chrome://devtools-api/";

class LowramApiSuiteUI : public content::WebUIController {
 public:
  explicit LowramApiSuiteUI(content::WebUI* web_ui);
  ~LowramApiSuiteUI() override;

  LowramApiSuiteUI(const LowramApiSuiteUI&) = delete;
  LowramApiSuiteUI& operator=(const LowramApiSuiteUI&) = delete;
};

class LowramApiSuiteUIConfig
    : public content::DefaultWebUIConfig<LowramApiSuiteUI> {
 public:
  LowramApiSuiteUIConfig()
      : DefaultWebUIConfig(content::kChromeUIScheme, kChromeUIDevToolsApiHost) {}
};

#endif  // CHROME_BROWSER_UI_WEBUI_LOWRAM_API_SUITE_LOWRAM_API_SUITE_UI_H_
