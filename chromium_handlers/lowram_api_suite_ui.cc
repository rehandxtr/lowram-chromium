// Copyright 2026 LowRAM Chromium contributors
// chrome://lowram-api — LowRAM API Development Suite (Postman-like SPA).

#include "chrome/browser/ui/webui/lowram_api_suite/lowram_api_suite_ui.h"

#include "chrome/browser/profiles/profile.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_ui.h"
#include "content/public/browser/web_ui_data_source.h"
#include "services/network/public/mojom/content_security_policy.mojom.h"

// Optional grit resources — present after //chrome/browser/resources/lowram_api_suite:resources
// is generated. When missing, the host still registers; resources pack at full build.
#if __has_include("chrome/grit/lowram_api_suite_resources.h")
#include "chrome/grit/lowram_api_suite_resources.h"
#include "chrome/grit/lowram_api_suite_resources_map.h"
#define LOWRAM_API_SUITE_HAS_GRIT 1
#else
#define LOWRAM_API_SUITE_HAS_GRIT 0
#endif

namespace {

void CreateAndAddLowramApiSuiteHTMLSource(Profile* profile) {
  content::WebUIDataSource* source = content::WebUIDataSource::CreateAndAdd(
      profile, kChromeUILowramApiHost);

#if LOWRAM_API_SUITE_HAS_GRIT
  source->AddResourcePaths(kLowramApiSuiteResources);
  source->SetDefaultResource(IDR_LOWRAM_API_SUITE_INDEX_HTML);
#else
  // Partial tree / pre-grit: host resolves; body empty until resources target builds.
  (void)source;
#endif

  // API testing needs broad connect-src (CORS still enforced by the network stack).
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
  CreateAndAddLowramApiSuiteHTMLSource(Profile::FromWebUI(web_ui));
}

LowramApiSuiteUI::~LowramApiSuiteUI() = default;
