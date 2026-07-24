#ifndef CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_THROTTLE_H_
#define CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_THROTTLE_H_

#include "third_party/blink/public/common/loader/url_loader_throttle.h"

namespace lowram_adblock {

class LowramAdblockThrottle : public blink::URLLoaderThrottle {
 public:
  LowramAdblockThrottle();
  ~LowramAdblockThrottle() override;

  LowramAdblockThrottle(const LowramAdblockThrottle&) = delete;
  LowramAdblockThrottle& operator=(const LowramAdblockThrottle&) = delete;

  // blink::URLLoaderThrottle:
  void WillStartRequest(network::ResourceRequest* request,
                        bool* defer) override;
  void WillRedirectRequest(
      net::RedirectInfo* redirect_info,
      const network::mojom::URLResponseHead& response_head,
      bool* defer,
      std::vector<std::string>* to_be_removed_request_headers,
      net::HttpRequestHeaders* modified_request_headers,
      net::HttpRequestHeaders* modified_cors_exempt_request_headers) override;

 private:
  void MaybeBlock(const GURL& url);
};

}  // namespace lowram_adblock

#endif  // CHROME_BROWSER_LOWRAM_ADBLOCK_LOWRAM_ADBLOCK_THROTTLE_H_
