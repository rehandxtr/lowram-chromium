#ifndef CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_PREFS_H_
#define CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_PREFS_H_

class PrefRegistrySimple;

namespace lowram_adblock {
namespace prefs {

// Master switch (default true).
extern const char kLowramAdblockEnabled[];

// Also block path-keyword hits (default true).
extern const char kLowramAdblockPathKeywordsEnabled[];

void RegisterLocalStatePrefs(PrefRegistrySimple* registry);

}  // namespace prefs
}  // namespace lowram_adblock

#endif  // CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_PREFS_H_
