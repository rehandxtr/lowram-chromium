#ifndef CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_SERVICE_H_
#define CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_SERVICE_H_

#include <atomic>
#include <string>
#include <unordered_set>
#include <vector>

#include "base/no_destructor.h"
#include "url/gurl.h"

namespace lowram_adblock {

// Process-wide built-in network ad/tracker blocker (not an extension).
// Lists loaded from DIR_EXE/adblock/ or essential fallback.
class LowramAdblockService {
 public:
  static LowramAdblockService* GetInstance();

  LowramAdblockService(const LowramAdblockService&) = delete;
  LowramAdblockService& operator=(const LowramAdblockService&) = delete;

  // Thread-safe after construction.
  bool ShouldBlock(const GURL& url) const;

  size_t domain_rule_count() const;
  size_t path_keyword_count() const;

 private:
  friend class base::NoDestructor<LowramAdblockService>;
  LowramAdblockService();
  ~LowramAdblockService();

  void Load();
  void LoadFileLines(const base::FilePath& path,
                     std::unordered_set<std::string>* out);
  void LoadEssentialFallback();
  bool HostBlocked(const std::string& host) const;

  std::unordered_set<std::string> domains_;
  std::vector<std::string> path_keywords_;
  std::atomic<bool> loaded_{false};
};

}  // namespace lowram_adblock

#endif  // CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_SERVICE_H_
