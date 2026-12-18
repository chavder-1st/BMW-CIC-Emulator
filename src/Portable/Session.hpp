#pragma once

#include "Client.hpp"
#include <condition_variable>
#include <deque>
#include <memory>
#include <mutex>
#include <thread>

namespace cic {

enum class Stage {
    disconnected, connecting, select, empty, busy, starting,
    booting, waiting, live, offline, error
};

struct Snapshot {
    Stage stage = Stage::disconnected;
    std::string id;
    std::vector<std::string> ready;
    int progress = 0;
    std::shared_ptr<const Frame> frame;
};

// A single latest frame, one pending connection and a bounded input queue.
// No local service or guest belongs to this object.
class Session {
public:
    explicit Session(unsigned short port = defaultPort);
    ~Session();
    Session(const Session&) = delete;
    Session& operator=(const Session&) = delete;

    void connect();
    bool start(const std::string& id);
    void disconnect();
    bool send(Input input);  // True if queued. Delivery is asynchronous.
    Snapshot snapshot() const;

private:
    const Client client_;
    mutable std::mutex mutex_;
    std::condition_variable changed_;
    Snapshot state_;
    std::deque<Input> inputs_;
    std::uint64_t generation_ = 0;
    bool stopping_ = false;
    std::thread frames_, controls_;

    void resetLocked(Stage stage);
    void shutdown();
    void failed(std::uint64_t generation, Stage stage);
    void monitor();
    void watch(std::uint64_t generation, std::string id);
    void dispatch();
};

} // namespace cic
