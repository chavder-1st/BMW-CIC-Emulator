#pragma once

#include <optional>
#include <string>
#include <string_view>

namespace cic::updates {

inline constexpr std::string_view currentVersion = "0.3.0";

struct Notice {
    std::string version;
    bool required;
};

// Only an explicit announcement of a newer release can produce a notice.
std::optional<Notice> parse(std::string_view text);
std::optional<Notice> check();
std::string releaseUrl(const Notice& notice);

#ifdef __OBJC__
bool allowAppLaunch();
#endif

} // namespace cic::updates
