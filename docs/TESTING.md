# Verification

Use `make check` from the repository root for the [native host](NATIVE.md) and [offline lab](LAB.md). Run `make review` in a graphical session for synthetic window captures in `build/cic-review/`.

## Legacy menu preview

Use `make -f Makefile.preview check` to test the older preview. Its build compiles for arm64, treats Swift warnings as errors, runs the same tests with and without optimization and assembles the Mac app. The graphical checks are separate and require a logged-in desktop.

| Suite | Coverage |
| --- | --- |
| Vehicle | Scenario replay, profiles, invalid samples, pressure calculations, simulation time, interruptions and recovery |
| Plugins | Data limits, schema, page input, suspension, switching, malformed manifests and bounded counters |
| Session | Empty first launch, nested menu selection, audio and phone independence, configuration, install, relaunch and removal |
| Repository | Offline URL validation, HTTP status, redirect handling and byte limits |

## Preview review

Run `make -f Makefile.preview review` in a graphical session. The executable starts with an empty registry, captures its own display, then loads two examples from the checkout for this run only. It simulates a push, a dial drag, a sensor override and reset, an app switch, a parking interruption and a fault. It checks row traversal in both layouts. Inspect the resulting PNGs in `build/review/` before using them in documentation. The full workspace PNG uses the Mac backing scale. The display exports use explicit pixel sizes.

The last test measures elapsed time around a model update and a synchronous AppKit draw. It alternates 50 home and 50 grid updates three times with the developer panel visible. This is a burst test. It excludes monitor presentation and does not measure video frame rate, input latency or head unit performance. The normal simulation advances in 100 ms steps. The initial local targets are a 95th percentile below 25 ms and less than 10 MiB of resident growth during the measured loop. These are review targets, not CI gates.

## Local observations

Apple silicon, macOS 27.2.1, Swift 6.4.2 in Swift 5 mode, SDK 27.2. All four test suites passed in both configurations. The native review passed. A representative 300-update sample took 1.239 s including loop overhead. Median update time was 4.10 ms and the 95th percentile was 4.65 ms. Resident memory was 172.31 MiB at the start and 172.36 MiB at the end. A short sample cannot rule out memory leaks.

Two builds from separate directories on this toolchain produced byte-identical executables, signed executables and icons. Rebuilds on a different SDK may vary. DMG metadata varies. Always verify against the checksum file for the corresponding image.

The local installer was exercised in a temporary home. It verified the package and declined a second installation over the existing app. Follow the [preview packaging guide](INSTALL-PREVIEW.md#local-package-test) to repeat the test. No BMW hardware or projection protocol was involved.
