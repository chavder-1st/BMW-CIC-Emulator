#pragma once

#include <map>
#include <stdexcept>
#include <string>

namespace cic {

// Startup is permitted only for an absent listener, never a malformed reply.
struct NoListener : std::runtime_error {
    NoListener() : std::runtime_error("IDEmu is offline") {}
};

struct Response {
    long status = 0;
    std::string body;
    std::map<std::string, std::string> headers;
};

// GET by default, JSON POST for a nonempty payload. HTTP errors are responses.
Response request(unsigned short port, const std::string& path, const std::string& post = {});

} // namespace cic
