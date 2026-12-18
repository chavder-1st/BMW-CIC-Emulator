#include "Client.hpp"
#include <algorithm>
#include <charconv>
#include <chrono>
#include <stdexcept>
#include <thread>
#include <utility>

namespace cic {

bool wire::validId(const std::string& id) {
    return !id.empty() && id.size() <= 128 &&
        id.find_first_not_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-") == std::string::npos;
}

bool Catalog::available(const std::string& id) const {
    return std::find(ready.begin(), ready.end(), id) != ready.end();
}

static std::string json(Response reply) {
    if (reply.status != 200 || reply.body.empty())
        throw std::runtime_error("IDEmu request failed");
    return std::move(reply.body);
}

Catalog Client::catalog() const {
    return wire::catalog(json(request(port_, "/api/state")));
}

Packages Client::packages() const {
    return wire::packages(json(request(port_, "/api/packages?kind=cic")));
}

void Client::post(const std::string& path, const std::string& body) const {
    wire::accepted(json(request(port_, path, body)));
}

void Client::start(const std::string& id) const {
    const auto list = catalog();
    if (!wire::validId(id) || !list.available(id) || !list.running.empty())
        throw std::runtime_error("CIC is unavailable or another guest is active");
    post("/api/env/" + id + "/start", R"({"cold":false})");
}

Runtime Client::status(const std::string& id) const {
    return wire::runtime(json(request(port_, "/api/run/status")), id);
}

std::optional<Frame> wire::decodeFrame(Response r, int64_t since) {
    if (r.status == 204 && r.body.empty()) return std::nullopt;
    if (r.status != 200 || r.body.size() != frameBytes ||
        r.headers["x-frame-w"] != std::to_string(width) ||
        r.headers["x-frame-h"] != std::to_string(height) ||
        r.headers["x-frame-fmt"] != "rgb")
        throw std::runtime_error("Invalid CIC frame");
    const auto& text = r.headers["x-frame-seq"];
    int64_t sequence = -1;
    const auto end = text.data() + text.size();
    const auto parsed = std::from_chars(text.data(), end, sequence);
    if (parsed.ec != std::errc{} || parsed.ptr != end || sequence < 0 || sequence == since)
        throw std::runtime_error("Invalid frame sequence");
    return Frame{sequence, std::move(r.body)};
}

std::optional<Frame> Client::frame(int64_t since) const {
    return wire::decodeFrame(request(port_, "/api/run/frame?since=" + std::to_string(since)), since);
}

void Client::send(const std::string& id, Input input) const {
    // The upstream input API addresses the current guest. Recheck its identity
    // on the input queue, including before releasing a button.
    auto check = [&] {
        if (status(id).booting) throw std::runtime_error("Guest is not ready");
    };
    check();
    if (input == Input::previous || input == Input::next) {
        post("/api/input/rotor", input == Input::next ? R"({"delta":1})" : R"({"delta":-1})");
    } else if (input >= Input::up && input <= Input::right) {
        const char* directions[] = {"up", "down", "left", "right"};
        const auto index = static_cast<int>(input) - static_cast<int>(Input::up);
        post("/api/input/tilt", std::string("{\"dir\":\"") + directions[index] + "\"}");
    } else if (input >= Input::menu && input <= Input::press) {
        const auto prefix = "{\"code\":" + std::to_string(static_cast<int>(input)) + ",\"val\":";
        post("/api/input/key", prefix + "1}");
        std::this_thread::sleep_for(std::chrono::milliseconds(80));
        check();
        post("/api/input/key", prefix + "0}");
    } else {
        throw std::invalid_argument("Unknown controller input");
    }
}

} // namespace cic
