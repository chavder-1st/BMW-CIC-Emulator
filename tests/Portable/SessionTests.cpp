#include "Session.hpp"
#include <chrono>
#include <iostream>
#include <stdexcept>
#include <thread>

namespace {
using namespace cic;
using namespace std::chrono_literals;

void require(bool ok, const char* message) {
    if (!ok) throw std::runtime_error(message);
}

Snapshot waitFor(const Session& session, Stage stage) {
    const auto deadline = std::chrono::steady_clock::now() + 4s;
    while (std::chrono::steady_clock::now() < deadline) {
        auto state = session.snapshot();
        if (state.stage == stage) return state;
        std::this_thread::sleep_for(5ms);
    }
    throw std::runtime_error("Expected stage " + std::to_string(int(stage)) +
                             ", got " + std::to_string(int(session.snapshot().stage)));
}

void exercise(unsigned short port, unsigned short offlinePort) {
    Session absent(offlinePort);
    absent.connect();
    // A bound, non-listening socket may be refused or time out depending on the OS.
    const auto deadline = std::chrono::steady_clock::now() + 4s;
    while (absent.snapshot().stage == Stage::connecting && std::chrono::steady_clock::now() < deadline)
        std::this_thread::sleep_for(5ms);
    const auto stage = absent.snapshot().stage;
    require(stage == Stage::offline || stage == Stage::error, "unreachable service");

    const auto peer = [port](const std::string& action) {
        require(request(port, "/api/test/" + action).status == 200, "fixture synchronization");
    };
    Session session(port);
    require(!session.send(Input::menu) && !session.start("cic"), "input before connect");
    session.connect();
    waitFor(session, Stage::empty);
    peer("busy");
    session.connect();
    waitFor(session, Stage::busy);
    require(!session.start("cic"), "start while another guest is active");

    peer("idle");
    session.connect();
    auto idle = waitFor(session, Stage::select);
    require(idle.ready == std::vector<std::string>{"one", "cic"}, "CIC list");
    require(!session.start("other") && !session.start("../one"), "invalid selection");
    peer("busy");
    require(session.start("one"), "queue valid selection");
    waitFor(session, Stage::error); // Client must notice a concurrent start.

    peer("idle");
    session.connect();
    waitFor(session, Stage::select);
    require(session.start("cic") && !session.start("one"), "start exactly once");
    const auto boot = waitFor(session, Stage::booting);
    require(boot.id == "cic" && boot.progress == 30 && !session.send(Input::menu),
            "boot input guard");
    peer("running");
    require(!waitFor(session, Stage::waiting).frame && !session.send(Input::menu),
            "input before first frame");
    peer("video");
    const auto live = waitFor(session, Stage::live);
    require(live.frame && live.frame->sequence == 17 && live.frame->rgb.size() == frameBytes,
            "first frame");
    require(!session.send(static_cast<Input>(99)), "bad input");
    peer("poll-held");
    require(session.send(Input::next), "queue input during long-poll");
    peer("input-held");
    int count = 0;
    for (int i = 0; i < 100; ++i) count += session.send(Input::menu);
    require(count == 12, "bounded input queue");

    // Both workers have requests in flight. Cancel without blocking or stopping the guest.
    session.disconnect();
    const auto off = session.snapshot();
    require(off.stage == Stage::disconnected && !off.frame && off.id.empty() && off.ready.empty(),
            "disconnect did not clear session");
    require(!session.send(Input::next), "disconnected input");
    session.connect();
    peer("release");
    auto attached = waitFor(session, Stage::live);
    require(attached.id == "cic" && attached.frame && attached.frame->sequence == 18,
            "stale response or missing attachment");
    require(live.frame->sequence == 17, "prior snapshot changed");
    peer("swap");
    require(!waitFor(session, Stage::error).frame && !session.send(Input::press),
            "wrong guest accepted");
    peer("broken");
    session.connect();
    require(!waitFor(session, Stage::error).frame, "bad frame accepted");
    peer("splash");
    session.connect();
    require(waitFor(session, Stage::booting).frame && !session.send(Input::next),
            "boot splash enabled input");
}
} // namespace

int main(int argc, char** argv) {
    try {
        require(argc == 3, "expected fixture and offline ports");
        exercise(static_cast<unsigned short>(std::stoi(argv[1])),
                 static_cast<unsigned short>(std::stoi(argv[2])));
        std::cout << "CIC background session tests passed.\n";
    } catch (const std::exception& e) {
        std::cerr << "Session test failed: " << e.what() << '\n';
        return 1;
    }
}
