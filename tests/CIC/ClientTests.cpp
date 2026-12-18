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
    const auto list = catalog(R"({"envs":[{"id":"f30","kind":"cic","build":{"state":"ready"}}],
                                  "running":"other-cic"})");
    expect(list.available("f30") && list.running == "other-cic", "lost active guest identity");
    for (const auto* json : {
             "{", "[]", R"({"envs":null,"running":null})",
             R"({"envs":[]})", R"({"envs":[42],"running":null})",
             R"({"envs":[],"running":false})", R"({"envs":[],"running":"f30\u0000x"})",
             R"({"envs":[{"kind":"cic","build":{"state":"ready"},"id":"f30"},
                         {"kind":"cic","build":{"state":"ready"},"id":"f30"}],"running":null})",
             R"({"envs":[{"kind":"cic","build":{"state":"ready"},"id":"../x"}],"running":null})"}) {
        rejects([&] { catalog(json); }, "accepted invalid catalog");
    }
    std::string envs = R"({"envs":[{})";
    for (int i = 1; i < 512; ++i) envs += ",{}";
    expect(catalog(envs + R"(],"running":null})").ready.empty(), "rejected catalog at limit");
    rejects([&] { catalog(envs + R"(,{}],"running":null})"); }, "accepted oversized catalog");
    auto swfl = packages(R"({"kind":"cic","items":[
        {"id":"000003a6","version":"008_090_002","found":true},
        {"id":"00000417","version":"008_090_002","found":false}]})");
    expect(swfl.missing.size() == 1 && swfl.missing.front() == "00000417"
           && swfl.version == "008_090_002", "wrong missing package");
    rejects([] { packages(R"({"kind":"cic","items":[]})"); }, "accepted empty package report");
    for (const auto* json : {
             R"({"kind":"cic","items":[{"id":"000003a6","version":"008_090_002","found":1},
                                      {"id":"00000417","version":"008_090_002","found":false}]})",
             R"({"kind":"cic","items":[{"id":"000003a6","version":"008_090_002","found":true},
                                      {"id":"00000417","version":"008_090_003","found":false}]})"}) {
        rejects([&] { packages(json); }, "accepted invalid package report");
    }
    accepted(" {\"ok\": true}\r\n");
    for (const auto* json : {"{}", R"({"ok":false})", R"({"ok":1})", R"({"ok":"true"})",
                             R"({"ok":true}{})", R"({"ok\u0000x":true})"}) {
        rejects([&] { accepted(json); }, "accepted invalid acknowledgement");
    }
#ifndef __OBJC__
    accepted(R"({"ok":true,"message":"It's C:\\u0000, \"quoted\"","nested":[{"k":true}]})");
    for (const auto* json : {"{'ok':true}", R"({"ok":true,"x":NaN})", R"({"ok":true,"x":Infinity})",
                             R"({"ok":false,"ok":true})", R"({"ok":true,"nested":[{"a":1,"\u0061":2}]})"}) {
        rejects([&] { accepted(json); }, "accepted nonstandard or ambiguous reply");
    }
    // The portable parser also guards its own input budget and nesting limit.
    rejects([] { accepted(std::string(1024 * 1024, ' ') + R"({"ok":true})"); }, "oversized JSON");
    rejects([] { accepted(std::string(R"({"ok":true})") + '\0'); }, "trailing NUL");
    rejects([] { accepted("{\"ok\":true,\"name\":\"\xff\"}"); }, "invalid UTF-8");
    rejects([] { accepted(std::string(R"({"ok":true,"nested":)") + std::string(64, '[') +
                          "0" + std::string(64, ']') + "}"); }, "deeply nested JSON");
#endif
    const auto state = runtime(
        R"({"kind":"cic","env":"f30","state":"booting","disp":[1280,480],"boot_pct":32.5})", "f30");
    expect(state.booting && state.progress == 32, "wrong fractional progress");
    for (const auto* json : {
             R"({"kind":"cic","env":"f30","state":"running","disp":[1280,480],"boot_pct":true})",
             R"({"kind":"cic","env":"f30","state":"running","disp":[1280,480],"boot_pct":"99"})",
             R"({"kind":"cic","env":"f30","state":"running","disp":["1280",480],"boot_pct":100})",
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
#ifdef __OBJC__
    @autoreleasepool
#endif
    {
        try {
            expect(argc == 2, "expected fixture port");
            const auto value = std::stoi(argv[1]);
            expect(value > 0 && value <= 65535, "invalid fixture port");
            const auto port = static_cast<unsigned short>(value);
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
