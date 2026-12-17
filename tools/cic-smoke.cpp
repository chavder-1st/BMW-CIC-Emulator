// Offline CPU/RAM smoke test for an external QEMU with the CIC High board.
// The only guest code is the synthetic SH-4 program below. No disk or ROM.
#include <array>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <iostream>
#include <poll.h>
#include <stdexcept>
#include <string>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace {
using Clock = std::chrono::steady_clock;
using namespace std::chrono_literals;

// Two little-endian instructions per loader word. P1 maps 0x88... to 0x08...
// in the CIC's first RAM bank. Store the sum 100 + 99 + ... + 1 and spin.
constexpr std::array<uint32_t, 6> program{
    0xe164e000, // mov #0,r0       mov #100,r1
    0x4110301c, // add r1,r0       dt r1
    0xd2028bfc, // bf -4           mov.l @(2,pc),r2
    0xaffe2202, // mov.l r0,@r2    bra .
    0x00090009, // nop (delay)     nop (alignment)
    0x88011000  // literal address of the result
};
constexpr uint32_t expected = 100 * 101 / 2;

std::vector<std::string> arguments(const char *path) {
    std::vector<std::string> args{
        path, "-M", "cic", "-m", "64", "-no-user-config", "-nodefaults",
        "-display", "none", "-nic", "none", "-qmp", "stdio", "-S"
    };
    unsigned address = 0x08010000;
    for (auto word : program) {
        char loader[80];
        std::snprintf(loader, sizeof loader, "loader,addr=0x%08x,data=0x%08x,data-len=4",
                      address, word);
        args.insert(args.end(), {"-device", loader});
        address += 4;
    }
    args.insert(args.end(), {"-device", "loader,addr=0x88010000,cpu-num=0"});
    return args;
}

// Only accept the exact physical address and a full word in QMP's escaped
// human-monitor reply. Ignore the greeting and asynchronous events.
bool hasWord(const std::string &reply, uint32_t value) {
    char field[64];
    std::snprintf(field, sizeof field, "\"08011000: 0x%08x\\r\\n\"", value);
    return reply.find("\"return\"") != std::string::npos &&
           reply.find(field) != std::string::npos;
}

struct Guest {
    pid_t pid;
    int channel;
    Clock::time_point deadline = Clock::now() + 10s;
    std::string pending{};

    ~Guest() {
        close(channel);
        if (pid > 0) {
            kill(pid, SIGKILL);
            while (waitpid(pid, nullptr, 0) < 0 && errno == EINTR) {}
        }
    }

    void checkTime() const {
        if (Clock::now() >= deadline) throw std::runtime_error("CIC guest timed out");
    }

    std::string request(std::string command) {
        command += '\n';
        if (send(channel, command.data(), command.size(), MSG_DONTWAIT | MSG_NOSIGNAL)
            != static_cast<ssize_t>(command.size())) throw std::runtime_error("QMP write failed");
        for (;;) {
            checkTime();
            auto end = pending.find('\n');
            if (end != std::string::npos) {
                auto line = pending.substr(0, end);
                pending.erase(0, end + 1);
                if (line.find("\"error\"") != std::string::npos)
                    throw std::runtime_error("QEMU rejected a monitor request");
                if (line.find("\"return\"") != std::string::npos) return line;
                continue;
            }
            pollfd descriptor{channel, POLLIN, 0};
            int ready = poll(&descriptor, 1, 100);
            if (ready == 0 || (ready < 0 && errno == EINTR)) continue;
            if (ready < 0) throw std::runtime_error("QMP poll failed");
            char buffer[1024];
            auto count = read(channel, buffer, sizeof buffer);
            if (count < 0 && errno == EINTR) continue;
            if (count <= 0) throw std::runtime_error("QEMU closed its monitor unexpectedly");
            pending.append(buffer, static_cast<size_t>(count));
            if (pending.size() > 8192) throw std::runtime_error("Oversized QMP reply");
        }
    }

    void finish() {
        request(R"({"execute":"quit"})");
        int status = 0;
        for (;;) {
            checkTime();
            auto result = waitpid(pid, &status, WNOHANG);
            if (result == pid) break;
            if (result < 0 && errno != EINTR) throw std::runtime_error("waitpid failed");
            usleep(10000);
        }
        pid = -1;
        if (!WIFEXITED(status) || WEXITSTATUS(status)) throw std::runtime_error("QEMU failed");
    }
};

void run(const char *path) {
    auto args = arguments(path);
    std::vector<char *> argv;
    for (auto &arg : args) argv.push_back(arg.data());
    argv.push_back(nullptr);
    // Keep host CIC_* socket and trace settings out of this isolated instance.
    const auto *libs = std::getenv("DYLD_LIBRARY_PATH");
    std::string searchPath = std::string("DYLD_LIBRARY_PATH=") + (libs ? libs : "");
    char *env[] = {libs ? searchPath.data() : nullptr, nullptr};
    int pair[2];
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, pair)) throw std::runtime_error("socketpair failed");
    auto pid = fork();
    if (!pid) {
        close(pair[0]);
        if (dup2(pair[1], STDIN_FILENO) < 0 || dup2(pair[1], STDOUT_FILENO) < 0) _exit(126);
        if (pair[1] > STDOUT_FILENO) close(pair[1]);
        execve(path, argv.data(), env);
        _exit(127);
    }
    close(pair[1]);
    Guest guest{pid, pair[0]};
    if (pid < 0) throw std::runtime_error("fork failed");
    constexpr auto readWord =
        R"({"execute":"human-monitor-command","arguments":{"command-line":"xp /1wx 0x08011000"}})";
    guest.request(R"({"execute":"qmp_capabilities"})");
    if (!hasWord(guest.request(readWord), 0)) throw std::runtime_error("Expected zeroed RAM");
    guest.request(R"({"execute":"cont"})");
    for (;;) {
        usleep(20000);
        auto reply = guest.request(readWord);
        if (hasWord(reply, expected)) break;
        if (!hasWord(reply, 0)) throw std::runtime_error("Unexpected SH-4 result");
    }
    guest.finish();
    std::cout << "CIC SH-4 guest passed: RAM[0x08011000] changed from 0 to " << expected << ".\n";
}

void selfTest() {
    auto args = arguments("qemu-system-sh4");
    const auto ok = R"({"return": "08011000: 0x000013ba\r\n"})";
    if (args.at(args.size() - 3) != "loader,addr=0x08010014,data=0x88011000,data-len=4" ||
        !hasWord(ok, expected) || hasWord(ok, 0) ||
        hasWord(R"({"return": "08011004: 0x000013ba\r\n"})", expected) ||
        hasWord(R"({"event": "08011000: 0x000013ba\r\n"})", expected))
        throw std::runtime_error("Loader or QMP response check failed");
    std::cout << "CIC loader and monitor self-test passed (no guest started).\n";
}
} // namespace

int main(int argc, char **argv) {
    try {
        if (argc == 2 && std::string(argv[1]) == "--self-test") selfTest();
        else if (argc == 2 && argv[1][0] == '/' && access(argv[1], X_OK) == 0) run(argv[1]);
        else {
            std::cerr << "Usage: cic-smoke --self-test | /absolute/path/to/qemu-system-sh4\n";
            return 2;
        }
        return 0;
    } catch (const std::exception &error) {
        std::cerr << "CIC smoke test failed: " << error.what() << '\n';
        return 1;
    }
}
