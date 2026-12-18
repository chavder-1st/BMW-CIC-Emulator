# CIC High roadmap

This repository targets CIC High only. Keep NBT and later head units in separate repositories. Keep phone projection and in-vehicle software separate from the desktop host.

## Desktop builds

- Keep controller, frame validation and transport behavior shared between the CMake desktop and Mac clients.
- Exercise synthetic inputs on Windows, Linux and macOS. Track real guest and hardware behavior separately.

## Native host

- Build the C++17 host with a thin Objective-C++ Mac interface. Keep Swift out of the native target.
- Keep the CPU and controller tests reproducible with synthetic inputs. Exercise the external CIC machine through a local process.
- Keep the earlier [menu preview](PREVIEW.md) available for comparison.

## Next validation

1. Validate an authorized, already prepared CIC guest in IDEmu. Record the guest version and test conditions without personal data.
2. Confirm first frame, German main menu, rotate, press, tilt, back and reconnect on that guest. Measure input latency and frame pacing.
3. Compare behavior across documented revisions. Record unsupported hardware separately from host bugs.
4. Evaluate independent CIC board improvements only after these tests are repeatable.

A successful CPU test or desktop preview alone is insufficient for a firmware compatibility claim.
