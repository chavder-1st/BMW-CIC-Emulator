#include "LabServices.hpp"

#include <iostream>
#include <stdexcept>

namespace {

using namespace cic::lab;

void expect(bool ok, const char* message) {
    if (!ok) throw std::runtime_error(message);
}

void phoneTest() {
    Services demo;
    demo.incoming();
    demo.accept();
    demo.hangUp();
    expect(demo.phone() == Phone::idle, "call without pairing");
    demo.pair();
    demo.accept();
    expect(demo.phone() == Phone::paired, "answer without ringing");
    demo.incoming();
    demo.tick();
    expect(demo.phone() == Phone::ringing && demo.callSeconds() == 0, "ringing");
    demo.hangUp();
    expect(demo.phone() == Phone::paired, "declined call");
    demo.incoming();
    demo.accept();
    demo.tick();
    demo.hangUp();
    expect(demo.phone() == Phone::paired && demo.callSeconds() == 0, "ended call");
}

void serviceTest() {
    Services demo;
    demo.requestService();
    demo.tick();
    demo.clearService();
    demo.tick();
    expect(demo.service() == Service::idle, "cancelled request");

    demo.pair();
    demo.incoming();
    demo.accept();
    demo.requestService();
    demo.tick();
    expect(demo.service() == Service::pending, "early receipt");
    demo.requestService();
    demo.tick();
    expect(demo.service() == Service::received, "missing receipt after two ticks");
    expect(demo.phone() == Phone::active && demo.callSeconds() == 2, "independent call time");
    demo.unpair();
    demo.tick();
    expect(demo.phone() == Phone::idle && demo.callSeconds() == 0, "unpair during call");
    expect(demo.service() == Service::received, "receipt lost on unpair");
    demo.clearService();
    expect(demo.service() == Service::idle, "receipt not cleared");
}

} // namespace

int main() {
    try {
        phoneTest();
        serviceTest();
        std::cout << "CIC lab service tests passed.\n";
    } catch (const std::exception& e) {
        std::cerr << "CIC lab service test failed: " << e.what() << '\n';
        return 1;
    }
}
