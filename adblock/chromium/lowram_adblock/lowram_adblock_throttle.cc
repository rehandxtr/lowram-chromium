#include "chrome/browser/lowram_adblock/lowram_adblock_throttle.h"

#include "chrome/browser/lowram_adblock/lowram_adblock_service.h"
#include "net/base/net_errors.h"
#include "net/url_request/redirect_info.h"
#include "services/network/public/cpp/resource_request.h"
#include "services/network/public/mojom/url_response_head.mojom.h"

namespace lowram_adblock {

LowramAdblockThrottle::LowramAdblockThrottle() = default;
LowramAdblockThrottle::~LowramAdblockThrottle() = default;

void LowramAdblockThrottle::MaybeBlock(const GURL& url) {
  if (LowramAdblockService::GetInstance()->ShouldBlock(url)) {
    delegate_->CancelWithError(net::ERR_BLOCKED_BY_CLIENT);
  }
}

void LowramAdblockThrottle::WillStartRequest(network::ResourceRequest* request,
                                             bool* defer) {
  *defer = false;
  MaybeBlock(request->url);
}

void LowramAdblockThrottle::WillRedirectRequest(
    net::RedirectInfo* redirect_info,
    const network::mojom::URLResponseHead& response_head,
    bool* defer,
    std::vector<std::string>* to_be_removed_request_headers,
    net::HttpRequestHeaders* modified_request_headers,
    net::HttpRequestHeaders* modified_cors_exempt_request_headers) {
  *defer = false;
  MaybeBlock(redirect_info->new_url);
}

}  // namespace lowram_adblock
