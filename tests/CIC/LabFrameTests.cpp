#include "LabFrame.hpp"

#include <filesystem>
#include <fstream>
#include <iostream>
#include <sys/stat.h>
#include <unistd.h>

namespace {

void expect(bool ok, const char* message) {
    if (!ok) throw std::runtime_error(message);
}

void test(const std::string& path) {
    using cic::readLabFrame;
    expect(!readLabFrame(path, -1), "missing file");
    // Magic, unsigned sequence 0xfe123456 and 1280 x 480, little endian.
    std::string bytes("IDFR\x56\x34\x12\xfe\x00\x05\0\0\xe0\x01\0\0", 16);
    auto save = [&] {
        std::ofstream out(path, std::ios::binary);
        out.exceptions(std::ios::badbit | std::ios::failbit);
        out.write(bytes.data(), bytes.size());
        out.close();
    };
    save();
    expect(!readLabFrame(path, -1), "partial header");
    bytes.resize(32 + cic::frameBytes, '\0');
    save();
    auto frame = readLabFrame(path, -1);
    expect(frame && frame->sequence == 0xfe123456 && frame->rgb == bytes.substr(32), "black frame");
    expect(!readLabFrame(path, frame->sequence), "duplicate sequence");
    bytes.replace(4, 4, 4, '\0');
    bytes[32] = 77;
    bytes.back() = 32;
    save();
    frame = readLabFrame(path, frame->sequence);
    expect(frame && frame->sequence == 0 && frame->rgb == bytes.substr(32), "wrapped sequence or RGB");

    std::filesystem::create_symlink(path, path + ".link");
    expect(!readLabFrame(path + ".link", -1), "followed link");
    expect(!readLabFrame(path + '\0' + "tail", -1), "truncated path");
    expect(mkfifo((path + ".fifo").c_str(), 0600) == 0, "create FIFO");
    expect(!readLabFrame(path + ".fifo", -1), "read FIFO");
    for (int offset : {0, 8, 12}) {
        bytes[offset] ^= 1;
        save();
        expect(!readLabFrame(path, -1), "wrong magic or geometry");
        bytes[offset] ^= 1;
    }
    bytes.push_back('x');
    save();
    expect(!readLabFrame(path, -1), "oversized RGB");
    bytes.resize(bytes.size() - 2);
    save();
    expect(!readLabFrame(path, -1), "short RGB");
}

} // namespace

int main() {
    char folder[] = "/tmp/cic-frame-XXXXXX";
    if (!mkdtemp(folder)) return 1;
    int result = 0;
    try {
        test(std::string(folder) + "/frame.rgb");
        std::cout << "CIC lab frame tests passed.\n";
    } catch (const std::exception& e) {
        std::cerr << "CIC lab frame test failed: " << e.what() << '\n';
        result = 1;
    }
    std::filesystem::remove_all(folder);
    return result;
}
