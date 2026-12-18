# Contributing

The active target is CIC High. Use C++ for host behavior and Objective-C++ for Mac integration. Keep the native build free of Swift. Use synthetic data for verification. Keep NBT work in its own repository.

Start with an issue describing the behavior. Include a deterministic test case, run `make check` and review any visual change at both display sizes. Use English for project documentation and include German and English UI text.

Open a pull request against `main` and wait for the required GitHub Actions checks. The same process applies to [update notices](docs/UPDATES.md). Report suspected vulnerabilities through the [private security channel](SECURITY.md).

Submit only original material you have the right to publish. Keep vehicle identifiers, hardware dumps and proprietary software out of issues and commits. The project license is pending.
