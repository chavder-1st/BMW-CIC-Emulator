#include "LabFrame.hpp"

#include <array>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace cic {
namespace {

using Header = std::array<uint8_t, 32>;

uint32_t word(const Header& h, size_t offset) {
    return h[offset] | (uint32_t(h[offset+1]) << 8) | (uint32_t(h[offset+2]) << 16) |
        (uint32_t(h[offset+3]) << 24);
}

struct File {
    int fd;
    ~File() { if (fd >= 0) close(fd); }
};

} // namespace

std::optional<Frame> readLabFrame(const std::string& path, int64_t since) noexcept try {
    if (path.find('\0') != std::string::npos) return std::nullopt;
    File file{open(path.c_str(), O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW | O_NOCTTY)};
    struct stat before{}, after{};
    Header header{}, check{};
    if (file.fd < 0 || fstat(file.fd, &before) || !S_ISREG(before.st_mode) ||
        before.st_size != static_cast<off_t>(header.size() + frameBytes) ||
        pread(file.fd, header.data(), header.size(), 0) != ssize_t(header.size()) ||
        word(header, 0) != 0x52464449 || word(header, 8) != width || word(header, 12) != height)
        return std::nullopt;
    const int64_t sequence = word(header, 4);
    if (sequence == since) return std::nullopt;

    // The guest updates this file in place. Drop a sample if a new frame
    // arrived during the read or the launcher replaced the session file.
    Frame frame{sequence, std::string(frameBytes, '\0')};
    if (pread(file.fd, frame.rgb.data(), frameBytes, header.size()) != ssize_t(frameBytes) ||
        pread(file.fd, check.data(), check.size(), 0) != ssize_t(check.size()) || check != header ||
        lstat(path.c_str(), &after) || after.st_dev != before.st_dev || after.st_ino != before.st_ino ||
        after.st_size != before.st_size || after.st_mtimespec.tv_sec != before.st_mtimespec.tv_sec ||
        after.st_mtimespec.tv_nsec != before.st_mtimespec.tv_nsec)
        return std::nullopt;
    return frame;
} catch (...) {
    return std::nullopt;
}

} // namespace cic
