#include "Pipe.hpp"
#include <chrono>
#include <thread>
#include <stdexcept>
#include <string_view>
#include <utility>
#ifdef _WIN32
#include <windows.h>
#else
#include <cerrno>
#include <csignal>
#include <fcntl.h>
#include <unistd.h>
#endif

namespace cic {
namespace {

#ifdef _WIN32
// Raw Win32 handles bypass CRT text mode (including CR/LF and Ctrl-Z).
std::size_t receive(char* destination, std::size_t size) {
    const auto input = GetStdHandle(STD_INPUT_HANDLE);
    DWORD available = 0, count = 0;
    if (!PeekNamedPipe(input, nullptr, 0, nullptr, &available, nullptr))
        throw std::runtime_error("Lab input closed");
    if (!available) return 0;
    const auto limit = available < size ? available : static_cast<DWORD>(size);
    if (!ReadFile(input, destination, limit, &count, nullptr) || !count)
        throw std::runtime_error("Lab read failed");
    return count;
}

void emit(unsigned char code) {
    DWORD count = 0;
    if (!WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), &code, 1, &count, nullptr) || count != 1)
        throw std::runtime_error("Lab output closed");
}
#else
std::size_t receive(char* destination, std::size_t size) {
    const auto n = ::read(STDIN_FILENO, destination, size);
    if (n > 0) return static_cast<std::size_t>(n);
    if (n == 0) throw std::runtime_error("Lab input closed");
    if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR) return 0;
    throw std::runtime_error("Lab read failed");
}

void emit(unsigned char code) {
    ssize_t n;
    do { n = ::write(STDOUT_FILENO, &code, 1); } while (n < 0 && errno == EINTR);
    if (n != 1) throw std::runtime_error("Lab output closed");
}
#endif

} // namespace

Pipe::Pipe() {
#ifndef _WIN32
    std::signal(SIGPIPE, SIG_IGN);
    for (int fd : {STDIN_FILENO, STDOUT_FILENO}) {
        const int flags = fcntl(fd, F_GETFL);
        if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0)
            throw std::runtime_error("Cannot configure lab pipes");
    }
#endif
    state_.stage = Stage::booting;
}

void Pipe::ready() const { emit(0xff); }

Snapshot Pipe::poll() {
    // At most one packet per poll, so even a busy producer yields to SDL.
    // Give the writer a chance to refill a small pipe between chunks of
    // a large frame. Idle and stalled pipes return to the event loop at once.
    const auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(2);
    bool active = false;
    for (;;) {
        const auto size = pending_ ? frameBytes : header_.size();
        auto* data = pending_ ? pending_->rgb.data() : header_.data();
        const auto count = receive(data + received_, size - received_);
        if (!count) {
            if (!active || std::chrono::steady_clock::now() >= deadline) return state_;
            std::this_thread::yield();
            continue;
        }
        active = true;
        received_ += count;
        if (received_ < size) continue;
        received_ = 0;
        if (pending_) {
            state_.frame = std::move(pending_);
        } else {
            const std::string_view kind(header_.data(), 4);
            std::uint32_t value = 0;
            for (int i = 7; i >= 4; --i)
                value = (value << 8) | static_cast<unsigned char>(header_[i]);
            if (kind == "FAIL")
                throw std::runtime_error("Lab backend failed (" + std::to_string(value) + ")");
            if (kind == "RGB3") {
                pending_ = std::make_shared<Frame>();
                pending_->sequence = value;
                pending_->rgb.resize(frameBytes);
                continue;
            }
            if (kind != "STEP" || value > 6) throw std::runtime_error("Invalid lab packet");
            if (static_cast<int>(value) < state_.progress) state_.frame.reset();
            state_.progress = static_cast<int>(value);
        }
        state_.stage = state_.progress < 6 ? Stage::booting :
                       state_.frame ? Stage::live : Stage::waiting;
        return state_;
    }
}

void Pipe::send(int code) const {
    if (state_.stage == Stage::live &&
        ((code >= 1 && code <= 14) || code == 28 || code == 56 || code == 57))
        emit(static_cast<unsigned char>(code));
}

void Pipe::stop() const { emit(0); }

} // namespace cic
