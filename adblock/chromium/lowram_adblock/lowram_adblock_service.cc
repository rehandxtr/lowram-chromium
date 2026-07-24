#include "chrome/browser/lowram_adblock/lowram_adblock_service.h"

#include <string_view>

#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/logging.h"
#include "base/no_destructor.h"
#include "base/path_service.h"
#include "base/strings/string_split.h"
#include "base/strings/string_util.h"

namespace lowram_adblock {
namespace {

constexpr const char* kEssentialHosts[] = {
    "google-analytics.com",
    "googletagmanager.com",
    "googlesyndication.com",
    "googleadservices.com",
    "doubleclick.net",
    "g.doubleclick.net",
    "pagead2.googlesyndication.com",
    "securepubads.g.doubleclick.net",
    "googletagservices.com",
    "2mdn.net",
    "adservice.google.com",
    "facebook.net",
    "connect.facebook.net",
    "pixel.facebook.com",
    "an.facebook.com",
    "scorecardresearch.com",
    "hotjar.com",
    "adsrvr.org",
    "amazon-adsystem.com",
    "taboola.com",
    "outbrain.com",
    "criteo.com",
    "criteo.net",
    "adnxs.com",
    "bat.bing.com",
    "clarity.ms",
    "ads.twitter.com",
    "analytics.twitter.com",
    "static.ads-twitter.com",
    "analytics.tiktok.com",
    "ads.tiktok.com",
    "moatads.com",
    "quantserve.com",
    "rlcdn.com",
    "bluekai.com",
    "krxd.net",
    "demdex.net",
    "omtrdc.net",
    "segment.io",
    "segment.com",
    "mixpanel.com",
    "amplitude.com",
    "fullstory.com",
    "newrelic.com",
    "nr-data.net",
};

constexpr const char* kEssentialPathKeywords[] = {
    "/pagead",        "/gtag/",      "/gtm.js",     "/google-analytics",
    "/googlesyndication", "/doubleclick", "/adsystem", "/facebook/tr",
    "/bat.js",        "/prebid",     "/gpt.js",     "/securepubads",
    "/adsrvr",        "/hotjar",
};

bool HostOrSuffixMatch(const std::string& host,
                       const std::unordered_set<std::string>& domains) {
  if (domains.count(host)) {
    return true;
  }
  size_t pos = 0;
  while ((pos = host.find('.', pos)) != std::string::npos) {
    ++pos;
    if (pos >= host.size()) {
      break;
    }
    if (domains.count(host.substr(pos))) {
      return true;
    }
  }
  return false;
}

}  // namespace

// static
LowramAdblockService* LowramAdblockService::GetInstance() {
  static base::NoDestructor<LowramAdblockService> instance;
  return instance.get();
}

LowramAdblockService::LowramAdblockService() {
  Load();
}

LowramAdblockService::~LowramAdblockService() = default;

void LowramAdblockService::LoadFileLines(
    const base::FilePath& path,
    std::unordered_set<std::string>* out) {
  std::string content;
  if (!base::ReadFileToString(path, &content)) {
    return;
  }
  for (const auto& line : base::SplitString(
           content, "\n", base::TRIM_WHITESPACE, base::SPLIT_WANT_NONEMPTY)) {
    if (line.empty() || line[0] == '#' || line[0] == '!') {
      continue;
    }
    out->insert(base::ToLowerASCII(line));
  }
}

void LowramAdblockService::LoadEssentialFallback() {
  for (const char* h : kEssentialHosts) {
    domains_.insert(h);
  }
  for (const char* p : kEssentialPathKeywords) {
    path_keywords_.emplace_back(p);
  }
}

void LowramAdblockService::Load() {
  base::FilePath exe_dir;
  if (base::PathService::Get(base::DIR_EXE, &exe_dir)) {
    const base::FilePath adblock_dir = exe_dir.AppendASCII("adblock");
    LoadFileLines(adblock_dir.AppendASCII("bundled_domains.txt"), &domains_);
    std::unordered_set<std::string> paths;
    LoadFileLines(adblock_dir.AppendASCII("bundled_path_keywords.txt"), &paths);
    path_keywords_.assign(paths.begin(), paths.end());
  }

  if (domains_.empty()) {
    LOG(WARNING) << "LowRAM adblock: list files missing; essentials only";
    LoadEssentialFallback();
  } else {
    for (const char* h : kEssentialHosts) {
      domains_.insert(h);
    }
    if (path_keywords_.empty()) {
      for (const char* p : kEssentialPathKeywords) {
        path_keywords_.emplace_back(p);
      }
    }
  }

  loaded_.store(true, std::memory_order_release);
  LOG(INFO) << "LowRAM built-in adblock: " << domains_.size() << " domains, "
            << path_keywords_.size() << " path keywords";
}

bool LowramAdblockService::HostBlocked(const std::string& host) const {
  return HostOrSuffixMatch(host, domains_);
}

bool LowramAdblockService::ShouldBlock(const GURL& url) const {
  if (!loaded_.load(std::memory_order_acquire) || !url.is_valid()) {
    return false;
  }
  if (!url.SchemeIsHTTPOrHTTPS()) {
    return false;
  }
  const std::string host = base::ToLowerASCII(url.host());
  if (host.empty()) {
    return false;
  }
  if (HostBlocked(host)) {
    return true;
  }
  const std::string path = base::ToLowerASCII(url.PathForRequest());
  for (const auto& kw : path_keywords_) {
    if (path.find(kw) != std::string::npos) {
      return true;
    }
  }
  return false;
}

size_t LowramAdblockService::domain_rule_count() const {
  return domains_.size();
}

size_t LowramAdblockService::path_keyword_count() const {
  return path_keywords_.size();
}

}  // namespace lowram_adblock
