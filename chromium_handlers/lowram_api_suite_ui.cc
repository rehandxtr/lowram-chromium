// Copyright 2026 LowRAM Chromium contributors
// chrome://devtools-api — API client WebUI (DevTools family).

#include "chrome/browser/ui/webui/lowram_api_suite/lowram_api_suite_ui.h"

#include "chrome/browser/profiles/profile.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_ui.h"
#include "content/public/browser/web_ui_data_source.h"
#include "services/network/public/mojom/content_security_policy.mojom.h"

#if __has_include("chrome/grit/lowram_api_suite_resources.h")
#include "chrome/grit/lowram_api_suite_resources.h"
#include "chrome/grit/lowram_api_suite_resources_map.h"
#define LOWRAM_API_SUITE_HAS_GRIT 1
#else
#define LOWRAM_API_SUITE_HAS_GRIT 0
#endif

namespace {

void CreateAndAddDevToolsApiHTMLSource(Profile* profile) {
  content::WebUIDataSource* source = content::WebUIDataSource::CreateAndAdd(
      profile, kChromeUIDevToolsApiHost);

#if LOWRAM_API_SUITE_HAS_GRIT
  source->AddResourcePaths(kLowramApiSuiteResources);
  source->SetDefaultResource(IDR_LOWRAM_API_SUITE_INDEX_HTML);
#else
  (void)source;
#endif

  // Dev-tool networking: broad connect-src; CORS still enforced by the network stack.
  source->OverrideContentSecurityPolicy(
      network::mojom::CSPDirectiveName::ConnectSrc,
      "connect-src * data: blob: ws: wss:;");
  source->OverrideContentSecurityPolicy(
      network::mojom::CSPDirectiveName::ScriptSrc,
      "script-src chrome://resources chrome://webui-test 'self';");
  source->OverrideContentSecurityPolicy(
      network::mojom::CSPDirectiveName::StyleSrc,
      "style-src 'self' 'unsafe-inline' chrome://resources;");
}

}  // namespace

LowramApiSuiteUI::LowramApiSuiteUI(content::WebUI* web_ui)
    : content::WebUIController(web_ui) {
  CreateAndAddDevToolsApiHTMLSource(Profile::FromWebUI(web_ui));
}

LowramApiSuiteUI::~LowramApiSuiteUI() = default;
