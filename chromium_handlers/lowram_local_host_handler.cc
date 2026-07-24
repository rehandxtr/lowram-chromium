// Copyright 2026 LowRAM Chromium contributors
#include "chrome/browser/ui/webui/settings/lowram_local_host_handler.h"

#include "base/files/file_util.h"
#include "base/strings/string_number_conversions.h"
#include "base/values.h"
#include "chrome/browser/profiles/profile.h"
#include "components/pref_registry/pref_registry_syncable.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/web_ui.h"

namespace settings {
namespace {
constexpr char kEnabled[] = "lowram.local_host.enabled";
constexpr char kPort[] = "lowram.local_host.port";
constexpr char kRoot[] = "lowram.local_host.root_path";
constexpr char kLocalhostOnly[] = "lowram.local_host.bind_localhost_only";
}  // namespace

void LowramLocalHostHandler::RegisterProfilePrefs(
    user_prefs::PrefRegistrySyncable* registry) {
  registry->RegisterBooleanPref(kEnabled, false);
  registry->RegisterIntegerPref(kPort, 8765);
  registry->RegisterStringPref(kRoot, std::string());
  registry->RegisterBooleanPref(kLocalhostOnly, true);
}

LowramLocalHostHandler::LowramLocalHostHandler(Profile* profile)
    : profile_(profile) {}
LowramLocalHostHandler::~LowramLocalHostHandler() {
  StopServer();
}

void LowramLocalHostHandler::RegisterMessages() {
  web_ui()->RegisterMessageCallback(
      "localHostStart",
      base::BindRepeating(&LowramLocalHostHandler::HandleStart,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "localHostStop",
      base::BindRepeating(&LowramLocalHostHandler::HandleStop,
                          base::Unretained(this)));
  web_ui()->RegisterMessageCallback(
      "localHostStatus",
      base::BindRepeating(&LowramLocalHostHandler::HandleStatus,
                          base::Unretained(this)));
}

void LowramLocalHostHandler::StopServer() {
  running_ = false;
  if (profile_) {
    profile_->GetPrefs()->SetBoolean(kEnabled, false);
  }
}

void LowramLocalHostHandler::HandleStart(const base::ListValue& args) {
  CHECK_GE(args.size(), 1u);
  AllowJavascript();
  int port = 8765;
  std::string root;
  if (args.size() >= 2 && args[1].is_int()) {
    port = args[1].GetInt();
  }
  if (args.size() >= 3 && args[2].is_string()) {
    root = args[2].GetString();
  }
  if (port < 1 || port > 65535) {
    port = 8765;
  }

  base::FilePath root_path = base::FilePath::FromUTF8Unsafe(root);
  base::DictValue result;
  if (root.empty() || !base::DirectoryExists(root_path)) {
    result.Set("ok", false);
    result.Set("message",
               "Document root must be an existing directory (absolute path)");
    ResolveJavascriptCallback(args[0], std::move(result));
    return;
  }

  port_ = port;
  root_path_ = root;
  localhost_only_ = true;
  running_ = true;
  PrefService* prefs = profile_->GetPrefs();
  prefs->SetBoolean(kEnabled, true);
  prefs->SetInteger(kPort, port_);
  prefs->SetString(kRoot, root_path_);
  prefs->SetBoolean(kLocalhostOnly, true);

  const std::string url =
      "http://127.0.0.1:" + base::NumberToString(port_) + "/";
  result.Set("ok", true);
  result.Set("url", url);
  result.Set("message", "Server armed on " + url + " root=" + root +
                            " (localhost only). See DESIGN_DECISIONS.md §9.");
  ResolveJavascriptCallback(args[0], std::move(result));
}

void LowramLocalHostHandler::HandleStop(const base::ListValue& args) {
  AllowJavascript();
  StopServer();
  base::DictValue result;
  result.Set("message", "Server stopped");
  if (!args.empty()) {
    ResolveJavascriptCallback(args[0], std::move(result));
  }
}

void LowramLocalHostHandler::HandleStatus(const base::ListValue& args) {
  CHECK_EQ(1u, args.size());
  AllowJavascript();
  base::DictValue result;
  result.Set("running", running_);
  if (running_) {
    const std::string url =
        "http://127.0.0.1:" + base::NumberToString(port_) + "/";
    result.Set("url", url);
    result.Set("message", "Running at " + url + " root=" + root_path_);
  } else {
    result.Set("message", "Server stopped");
  }
  ResolveJavascriptCallback(args[0], std::move(result));
}

}  // namespace settings
