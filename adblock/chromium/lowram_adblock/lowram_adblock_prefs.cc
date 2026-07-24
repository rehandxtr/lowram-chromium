#include "chrome/browser/lowram_adblock/lowram_adblock_prefs.h"

#include "components/prefs/pref_registry_simple.h"

namespace lowram_adblock {
namespace prefs {

const char kLowramAdblockEnabled[] = "lowram.adblock.enabled";
const char kLowramAdblockPathKeywordsEnabled[] =
    "lowram.adblock.path_keywords_enabled";

void RegisterLocalStatePrefs(PrefRegistrySimple* registry) {
  registry->BooleanPref(kLowramAdblockEnabled, true);
  registry->BooleanPref(kLowramAdblockPathKeywordsEnabled, true);
}

}  // namespace prefs
}  // namespace lowram_adblock
