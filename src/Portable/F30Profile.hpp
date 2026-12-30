#pragma once

namespace cic {
// Supplied reference data, independent of the host and any guest.
// The production month is unknown. No identifiers are read from a vehicle.
struct F30Profile {
    static constexpr auto model="330d";
    static constexpr auto series="F30";
    static constexpr auto year="2012";
    static constexpr auto system="CIC HIGH";
    static constexpr auto revision="CIC_L6_1107_Release";
    static constexpr auto build="B1107-501-1123S Build46";
};
} // namespace cic
