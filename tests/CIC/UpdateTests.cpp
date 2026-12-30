#include "Updates.hpp"

#include <cstdlib>
#include <iostream>
#include <stdexcept>

namespace {
void require(bool condition) {
    if (!condition) throw std::runtime_error("Unexpected update policy result");
}
}

int main() {
    using namespace cic::updates;
    // The test suite must never fetch a live announcement, even in a release build.
#ifdef _WIN32
    require(_putenv_s("CHAVDER_CIC_OFFLINE", "1") == 0);
#else
    require(setenv("CHAVDER_CIC_OFFLINE", "1", 1) == 0);
#endif
    require(!check());
    require(!parse("required " + std::string(currentVersion) + "\n"));
    require(!parse("optional " + std::string(currentVersion) + "\n"));
    const auto required = parse("required 0.4.0\n");
    const auto optional = parse("optional 0.10.0\r\n");
    require(required && required->required && required->version == "0.4.0");
    require(optional && !optional->required && optional->version == "0.10.0");
    require(!parse("optional 0.3.0"));
    require(!parse("optional 0.3.1"));
    require(parse("optional 0.3.3").has_value());
    require(parse("required 1.0.0").has_value());
    require(parse("optional 999999.999999.999999").has_value());
    require(releaseUrl(*required) == "https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.4.0");
    require(releaseUrl({"1.0.0/../../redirect", false}).empty());

    for (const char* invalid : {
        "", "off\n", "off 0.4.0", "required", "optional ", "optional 0.2.999999",
        "REQUIRED 1.0.0", "notify 1.0.0", "required v1.0.0", "required +1.0.0", "optional -1.0.0",
        "optional .0.0", "optional 1..0", "optional 1.0.", "optional 1.0", "required 1.0.0.1",
        "required 01.0.0", "optional 0.04.0", "optional 1.0.00", "required 1000000.0.0",
        "optional 0.1000000.0", "optional 0.4.1000000", "required 42949672960.0.0",
        " optional 1.0.0", "required  1.0.0", "required\t1.0.0", "optional 1.0.0 ",
        "optional 1.0.0\r", "optional 1.0.0\n\n", "optional 1.0.0\nrequired 1.0.1",
        "required 1.0.0-rc", "optional 1.0.0+build", "required 1.0.0 https://example.org"
    }) require(!parse(invalid));
    require(!parse(std::string("optional 1.0.0") + '\0' + "hidden"));
    require(!parse("required 1.0.0" + std::string(101, '0')));
    std::cout << "Desktop update policy tests passed offline.\n";
}
