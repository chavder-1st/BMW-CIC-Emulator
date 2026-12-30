# CIC High roadmap

This repository targets CIC High only. Keep NBT and later head units in separate repositories. Keep phone projection and in-vehicle software separate from the desktop host.

## Desktop builds

- The development build includes an [independent F30 330d (2012) test profile](docs/DESKTOP.md#f30-test-profile). Its reference labels and synthetic trip values describe the offline demo. The released 0.3.1 installers are unchanged.
- Keep controller, frame validation and transport behavior shared between the CMake desktop and Mac clients.
- Exercise synthetic inputs on Windows, Linux and macOS. Track real guest and hardware behavior separately.

## Native host

- Build the C++17 host with a thin Objective-C++ Mac interface. Keep Swift out of the native target.
- Keep the CPU and controller tests reproducible with synthetic inputs. Exercise the external CIC machine through a local process.
- Keep the earlier [menu preview](PREVIEW.md) available for comparison.

## Next validation

1. Verify the revision of an authorized, already prepared CIC guest independently. Keep private captures, images and logs outside this repository.
2. Repeat first-frame, German menu, rotation, press, tilt, back and timing checks through a local IDEmu service. Confirm disconnect and reattachment to the same running guest. Reopening a direct lab frame reader only tests that reader.
3. Compare behavior across documented revisions. Record unsupported hardware separately from host bugs.
4. Evaluate independent CIC board improvements only after these tests are repeatable.

A successful CPU test or desktop preview alone is insufficient for a firmware compatibility claim.
