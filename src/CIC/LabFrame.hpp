#pragma once

#include "Client.hpp"

namespace cic {

// Missing, unchanged and incomplete frames all leave the current display intact.
std::optional<Frame> readLabFrame(const std::string& path, int64_t since) noexcept;

} // namespace cic
