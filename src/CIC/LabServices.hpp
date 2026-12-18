#pragma once

#include <limits>

namespace cic::lab {

enum class Phone { idle, paired, ringing, active };
enum class Service { idle, pending, received };

// Local demonstration only. The caller advances time in one-second steps.
class Services {
public:
    Phone phone() const noexcept { return phone_; }
    int callSeconds() const noexcept { return callSeconds_; }
    Service service() const noexcept { return service_; }

    void pair() noexcept {
        if (phone_ == Phone::idle) phone_ = Phone::paired;
    }

    void incoming() noexcept {
        if (phone_ == Phone::paired) phone_ = Phone::ringing;
    }

    void accept() noexcept {
        if (phone_ == Phone::ringing) phone_ = Phone::active;
    }

    void hangUp() noexcept {
        if (phone_ == Phone::ringing || phone_ == Phone::active) {
            phone_ = Phone::paired;
            callSeconds_ = 0;
        }
    }

    void unpair() noexcept {
        phone_ = Phone::idle;
        callSeconds_ = 0;
    }

    void requestService() noexcept {
        if (service_ == Service::idle) {
            service_ = Service::pending;
            remaining_ = 2;
        }
    }

    void clearService() noexcept {
        service_ = Service::idle;
        remaining_ = 0;
    }

    void tick() noexcept {
        if (phone_ == Phone::active && callSeconds_ < std::numeric_limits<int>::max()) ++callSeconds_;
        if (service_ == Service::pending && --remaining_ == 0) service_ = Service::received;
    }

private:
    Phone phone_ = Phone::idle;
    Service service_ = Service::idle;
    int callSeconds_ = 0;
    int remaining_ = 0;
};

} // namespace cic::lab
