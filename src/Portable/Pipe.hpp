#pragma once

#include "Session.hpp"
#include <array>
#include <cstdint>

namespace cic {

// Single-process lab transport. The SDL thread polls the inherited byte stream,
// retaining one complete display plus any partially received packet.
class Pipe {
public:
    Pipe();
    void ready() const;
    Snapshot poll();
    void send(int code) const;
    void stop() const;

private:
    Snapshot state_;
    std::array<char, 8> header_{};
    std::size_t received_ = 0;
    std::shared_ptr<Frame> pending_;
};

} // namespace cic
