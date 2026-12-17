#include "Client.hpp"

#include <iostream>
#include <stdexcept>

namespace {

void expect(bool condition, const char* message) {
    if (!condition) throw std::runtime_error(message);
}

template<typename Operation>
void rejects(Operation operation, const char* message) {
    try {
        operation();
    } catch (const std::runtime_error&) {
        return;
    }
    throw std::runtime_error(message);
}

void testJSON() {
    using namespace cic::wire;
    for (const auto* json : {
             "{", "[]", R"({"envs":null,"running":null})",
             R"({"envs":[{"kind":"cic","build":{"state":"ready"},"id":"../x"}],"running":null})"}) {
        rejects([&] { catalog(json); }, "accepted invalid catalog");
    }
    auto swfl = packages(R"({"kind":"cic","items":[
        {"id":"000003a6","version":"008_090_002","found":true},
        {"id":"00000417","version":"008_090_002","found":false}]})");
    expect(swfl.missing.size() == 1 && swfl.missing.front() == "00000417"
           && swfl.version == "008_090_002", "wrong missing package");
    rejects([] { packages(R"({"kind":"cic","items":[]})"); }, "accepted empty package report");
    accepted(R"({"ok":true})");
    for (const auto* json : {"{}", R"({"ok":false})", R"({"ok":1})"}) {
        rejects([&] { accepted(json); }, "accepted invalid acknowledgement");
    }
    for (const auto* json : {
             R"({"kind":"cic","env":"f30","state":"running","disp":[1280,480],"boot_pct":true})",
             R"({"kind":"mgu7","env":"f30","state":"running","disp":[1280,480],"boot_pct":100})",
             R"({"kind":"cic","env":"f30","state":"stopped","disp":[1280,480],"boot_pct":100})",
             R"({"kind":"cic","env":"f30","state":"running","disp":[1440,540],"boot_pct":100})",
             R"({"kind":"cic","env":"f30","state":"running","disp":[1280,480],"boot_pct":101})"}) {
        rejects([&] { runtime(json, "f30"); }, "accepted invalid runtime");
    }
}

void testClient(unsigned short port) {
    using namespace cic;
    Client client(port);
    auto list = client.catalog();
    expect(list.ready.size() == 1 && list.available("f30") && list.running.empty(), "wrong catalog");
    for (const auto* id : {"other", "unfinished", "missing", "../f30"}) {
        rejects([&] { client.start(id); }, "started unavailable guest");
    }
    client.start("f30");
    rejects([&] { client.start("f30"); }, "restarted running guest");
    auto status = client.status("f30");
    expect(status.booting && status.progress == 30, "wrong boot progress");
    rejects([&] { client.send("f30", Input::press); }, "controlled booting guest");

    // The fixture finishes booting when the first frame arrives.
    auto frame = client.frame(-1);
    expect(frame && frame->sequence == 7 && frame->rgb.size() == frameBytes &&
           frame->rgb.front() == '\0' && static_cast<unsigned char>(frame->rgb.back()) == 255,
           "wrong RGB frame");
    expect(!client.frame(7), "204 produced a frame");
    rejects([&] { client.frame(8); }, "accepted truncated frame");
    rejects([&] { client.frame(9); }, "accepted incorrect frame dimensions");
    rejects([&] { client.frame(10); }, "accepted repeated frame sequence");
    expect(!client.status("f30").booting, "guest did not finish booting");
    for (auto input : {Input::press, Input::left, Input::previous, Input::next}) {
        client.send("f30", input);
    }

    // The peer changes the active environment immediately after MENU down.
    rejects([&] { client.send("f30", Input::menu); }, "released key on another guest");
    rejects([&] { client.send("f30", Input::next); }, "controlled another guest");
    rejects([&] { client.start("f30"); }, "replaced another guest");
}

void testTransport(unsigned short port) {
    using cic::request;
    expect(request(port, "/api/redirect").status == 302, "followed redirect");
    for (const auto* path : {"/api/oversize", "/api/run/frame?since=11", "/api/headers",
                             "/api/../outside", "/api/state\r\nX-Injected: true"}) {
        rejects([&] { request(port, path); }, "accepted oversized response or unsafe path");
    }
}

} // namespace

int main(int argc, char** argv) {
    @autoreleasepool {
        try {
            expect(argc == 2, "expected fixture port");
            const auto port = std::stoi(argv[1]);
            expect(port > 0 && port <= 65535, "invalid fixture port");
            testJSON();
            testClient(port);
            testTransport(port);
        } catch (const std::exception& e) {
            std::cerr << "CIC client test failed: " << e.what() << '\n';
            return 1;
        }
    }
    return 0;
}
