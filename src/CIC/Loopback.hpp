#pragma once

#include <map>
#include <string>

namespace cic {

struct Response {
    long status = 0;
    std::string body;
    std::map<std::string, std::string> headers;
};

// GET by default, JSON POST for a nonempty payload. HTTP errors are responses.
Response request(unsigned short port, const std::string& path, const std::string& post = {});

} // namespace cic
