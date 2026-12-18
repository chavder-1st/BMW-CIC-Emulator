#include "Updates.hpp"

#include <array>
#include <charconv>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <memory>

#ifndef CIC_REVIEW
#include <curl/curl.h>
#endif

namespace cic::updates {
namespace {

constexpr std::size_t limit = 100;
using Version = std::array<std::uint32_t, 3>;

std::optional<Version> triplet(std::string_view text) {
    if (text.empty() || text.size() > limit) return std::nullopt;
    Version result{};
    const auto* start = text.data();
    const auto* end = start + text.size();
    for (std::size_t i = 0; i < result.size(); ++i) {
        const auto part = std::from_chars(start, end, result[i]);
        if (part.ec != std::errc{} || part.ptr - start > 6 ||
            (*start == '0' && part.ptr - start > 1)) return std::nullopt;
        if (i == result.size() - 1) {
            if (part.ptr != end) return std::nullopt;
        } else {
            if (part.ptr == end || *part.ptr != '.') return std::nullopt;
            start = part.ptr + 1;
        }
    }
    return result;
}

#ifndef CIC_REVIEW
constexpr char announcement[] =
    "https://raw.githubusercontent.com/chavder-1st/BMW-CIC-Emulator/main/updates/desktop.txt";

struct Reply {
    char bytes[limit];
    std::size_t used = 0;
};

// The same cap applies to chunked bodies and responses with no declared size.
std::size_t receive(char* data, std::size_t size, std::size_t count, void* context) noexcept {
    auto& reply = *static_cast<Reply*>(context);
    if (!size || count > (limit - reply.used) / size) return 0;
    const auto length = size * count;
    std::memcpy(reply.bytes + reply.used, data, length);
    reply.used += length;
    return length;
}
#endif

} // namespace

std::optional<Notice> parse(std::string_view text) {
    if (text.size() > limit) return std::nullopt;
    if (!text.empty() && text.back() == '\n') {
        text.remove_suffix(1);
        if (!text.empty() && text.back() == '\r') text.remove_suffix(1);
    }
    const auto prefix = text.substr(0, 9);
    if (prefix != "required " && prefix != "optional ") return std::nullopt;
    text.remove_prefix(prefix.size());
    const auto announced = triplet(text);
    const auto installed = triplet(currentVersion);
    if (!announced || !installed || *announced <= *installed) return std::nullopt;
    return Notice{std::string(text), prefix == "required "};
}

std::string releaseUrl(const Notice& notice) {
    if (!triplet(notice.version)) return {};
    return "https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v" + notice.version;
}

std::optional<Notice> check() {
#ifdef CIC_REVIEW
    return std::nullopt;
#else
    const char* offline = std::getenv("CHAVDER_CIC_OFFLINE");
    if (offline && std::string_view(offline) == "1") return std::nullopt;

    // One fixed HTTPS request. Do not fetch a release list, download an asset or
    // send local version, environment, controller or guest data.
    if (curl_global_init(CURL_GLOBAL_DEFAULT) != CURLE_OK) return std::nullopt;
    struct Cleanup { ~Cleanup() { curl_global_cleanup(); } } cleanup;
    std::unique_ptr<CURL, decltype(&curl_easy_cleanup)> handle(curl_easy_init(), curl_easy_cleanup);
    CURL* curl = handle.get();
    Reply reply{};
    long status = 0;
    if (!curl ||
        curl_easy_setopt(curl, CURLOPT_URL, announcement) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 0L) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT_MS, 900L) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_TIMEOUT_MS, 1500L) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_MAXFILESIZE, static_cast<long>(limit)) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, receive) != CURLE_OK ||
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, &reply) != CURLE_OK ||
        curl_easy_perform(curl) != CURLE_OK ||
        curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status) != CURLE_OK || status != 200)
        return std::nullopt;
    return parse({reply.bytes, reply.used});
#endif
}

} // namespace cic::updates
