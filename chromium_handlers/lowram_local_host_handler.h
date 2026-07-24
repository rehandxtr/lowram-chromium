// Copyright 2026 LowRAM Chromium contributors
#ifndef CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_LOCAL_HOST_HANDLER_H_
#define CHROME_BROWSER_UI_WEBUI_SETTINGS_LOWRAM_LOCAL_HOST_HANDLER_H_

#include <string>

#include "base/memory/raw_ptr.h"
#include "chrome/browser/ui/webui/settings/settings_page_ui_handler.h"

class Profile;

namespace user_prefs {
class PrefRegistrySyncable;
}

namespace settings {

class LowramLocalHostHandler : public SettingsPageUIHandler {
 public:
  explicit LowramLocalHostHandler(Profile* profile);
  ~LowramLocalHostHandler() override;
  LowramLocalHostHandler(const LowramLocalHostHandler&) = delete;
  LowramLocalHostHandler& operator=(const LowramLocalHostHandler&) = delete;

  void RegisterMessages() override;
  void OnJavascriptAllowed() override {}
  void OnJavascriptDisallowed() override { StopServer(); }

  static void RegisterProfilePrefs(user_prefs::PrefRegistrySyncable* registry);

 private:
  void HandleStart(const base::ListValue& args);
  void HandleStop(const base::ListValue& args);
  void HandleStatus(const base::ListValue& args);
  void StopServer();

  raw_ptr<Profile> profile_;
  bool running_ = false;
  int port_ = 8765;
  std::string root_path_;
  bool localhost_only_ = true;
};

}  // namespace settings

#endif
