#include "Loopback.hpp"

#include <curl/curl.h>

#include <cstddef>
#include <memory>
#include <stdexcept>
#include <string_view>

namespace cic {
namespace {

constexpr std::size_t maxJSON = 1024 * 1024;
constexpr std::size_t maxFrame = 1280 * 480 * 3;

void check(CURLcode result) {
    if (result != CURLE_OK) {
        throw std::runtime_error(curl_easy_strerror(result));
    }
}

struct CurlLibrary {
    CurlLibrary() { check(curl_global_init(CURL_GLOBAL_DEFAULT)); }
    ~CurlLibrary() { curl_global_cleanup(); }
};

struct Sink {
    Response& response;
    std::size_t bodyBudget;
    std::size_t headerBudget = 16 * 1024;
};

// Keep allocations bounded, including chunked responses. Exceptions must not
// escape through libcurl's C callbacks. Returning zero aborts the transfer.
std::size_t body(char* bytes, std::size_t size, std::size_t count, void* context) noexcept {
    auto& sink = *static_cast<Sink*>(context);
    if (!size || count > sink.bodyBudget / size) return 0;
    const auto length = size * count;
    try {
        sink.response.body.append(bytes, length);
        sink.bodyBudget -= length;
        return length;
    } catch (...) {
        return 0;
    }
}

std::size_t header(char* bytes, std::size_t size, std::size_t count, void* context) noexcept {
    auto& sink = *static_cast<Sink*>(context);
    if (!size || count > sink.headerBudget / size) return 0;
    const auto length = size * count;
    sink.headerBudget -= length;
    const std::string_view line(bytes, length);
    try {
        auto& headers = sink.response.headers;
        if (line.substr(0, 5) == "HTTP/") {
            headers.clear(); // Discard headers from an interim response.
            return length;
        }
        const auto colon = line.find(':');
        if (colon == 0 || colon == line.npos) return length;
        std::string name(line.substr(0, colon));
        for (auto& ch : name) {
            if (ch >= 'A' && ch <= 'Z') ch += 'a' - 'A';
        }
        const auto first = line.find_first_not_of(" \t\r\n", colon + 1);
        const auto last = line.find_last_not_of(" \t\r\n");
        headers[name] = first == line.npos ? std::string_view{} : line.substr(first, last - first + 1);
        return length;
    } catch (...) {
        return 0;
    }
}

} // namespace

Response request(unsigned short port, const std::string& path, const std::string& post) {
    // IDEmu uses simple path segments and numeric frame queries.
    constexpr auto allowed = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~/?:=&";
    if (!port || path.size() > 2048 || path.compare(0, 5, "/api/") != 0 ||
        path.find_first_not_of(allowed) != path.npos || path.find("..") != path.npos ||
        post.size() > maxJSON) {
        throw std::runtime_error("Invalid local API request");
    }

    static const CurlLibrary library;
    const auto url = "http://127.0.0.1:" + std::to_string(port) + path;
    const bool frame = path == "/api/run/frame" || path.find("/api/run/frame?") == 0;
    Response response;
    Sink sink{response, frame ? maxFrame : maxJSON};
    std::unique_ptr<curl_slist, decltype(&curl_slist_free_all)> headers(nullptr, curl_slist_free_all);
    std::unique_ptr<CURL, decltype(&curl_easy_cleanup)> handle(curl_easy_init(), curl_easy_cleanup);
    auto* curl = handle.get();
    if (!curl) throw std::runtime_error("Cannot initialize local HTTP request");

    check(curl_easy_setopt(curl, CURLOPT_URL, url.c_str()));
    check(curl_easy_setopt(curl, CURLOPT_PROXY, ""));
    check(curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 0L));
    check(curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L));
    check(curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT_MS, 750L));
    check(curl_easy_setopt(curl, CURLOPT_TIMEOUT_MS, 3500L));
    check(curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, body));
    check(curl_easy_setopt(curl, CURLOPT_WRITEDATA, &sink));
    check(curl_easy_setopt(curl, CURLOPT_HEADERFUNCTION, header));
    check(curl_easy_setopt(curl, CURLOPT_HEADERDATA, &sink));
    if (!post.empty()) {
        headers.reset(curl_slist_append(nullptr, "Content-Type: application/json"));
        if (!headers) throw std::runtime_error("Cannot prepare JSON request");
        check(curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers.get()));
        check(curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, static_cast<long>(post.size())));
        check(curl_easy_setopt(curl, CURLOPT_POSTFIELDS, post.c_str()));
    }
    const auto result = curl_easy_perform(curl);
    if (result == CURLE_COULDNT_CONNECT) throw NoListener();
    check(result);
    check(curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &response.status));
    return response;
}

} // namespace cic
