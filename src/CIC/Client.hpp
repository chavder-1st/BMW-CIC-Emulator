#pragma once

#include "Loopback.hpp"
#include <cstddef>
#include <cstdint>
#include <optional>
#include <vector>

namespace cic {

constexpr unsigned short defaultPort = 8765;
constexpr int width = 1280, height = 480;
constexpr std::size_t frameBytes = width * height * 3;

struct Catalog {
    std::vector<std::string> ready;
    std::string running;
    bool available(const std::string& id) const;
};

struct Packages {
    std::vector<std::string> missing;
    std::string version;
};

struct Runtime {
    bool booting;
    int progress;
};

struct Frame {
    int64_t sequence;
    std::string rgb;
};

enum class Input {
    menu = 1, back, option, media, radio, phone, navigation, press,
    up, down, left, right, previous, next
};

class Client {
public:
    explicit Client(unsigned short port = defaultPort) : port_(port) {}
    unsigned short port() const { return port_; }
    Catalog catalog() const;
    Packages packages() const;
    // Explicit user action only. Attaching never stops an existing guest.
    void start(const std::string& id) const;
    Runtime status(const std::string& id) const;
    std::optional<Frame> frame(int64_t since) const;
    void send(const std::string& id, Input input) const;
private:
    unsigned short port_;
    void post(const std::string& path, const std::string& body) const;
};

namespace wire {
Catalog catalog(const std::string& json);
Packages packages(const std::string& json);
Runtime runtime(const std::string& json, const std::string& expected);
void accepted(const std::string& json);
std::optional<Frame> decodeFrame(Response response, int64_t since);
bool validId(const std::string& id);
}

} // namespace cic
