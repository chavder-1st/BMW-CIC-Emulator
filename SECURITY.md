# Security policy

## Report a vulnerability privately

[Open a private security report on GitHub](https://github.com/chavder-1st/BMW-CIC-Emulator/security/advisories/new). Sign in and select **Report a vulnerability** on the [repository security page](https://github.com/chavder-1st/BMW-CIC-Emulator/security) if the direct link fails. If neither route works, open a public issue asking for a private contact channel. Leave the vulnerability and all technical details out of that issue.

Please include the following in the private report.

- The version or commit, operating system, CPU architecture and affected component.
- What you expected, what happened, the potential impact and any prerequisites.
- Minimal steps with synthetic inputs on an isolated local setup. Describe sensitive results in words.

Keep credentials, tokens, certificates, VINs, device identifiers, contacts, location history, guest images, original logs and screenshots private. Do not attach real vehicle files, even to a private report. If a credential was exposed, revoke it with its issuer. Coordinate disclosure through the report before publishing details.

## Scope and versions

Development focuses on the current `main` branch. Report issues in older builds too and identify the affected version. There is no separate maintenance branch, guaranteed backport or fixed response time.

The desktop applications, controller and frame handling, local launchers, build workflows and update notices are in scope. For a problem in a separate dependency such as IDEmu, QEMU or Docker, contact that project's maintainers privately too. Test only systems and files you have permission to use. Keep experiments away from real vehicles.

## Running the lab

- Use trusted application builds, runtimes, board sources and images. A checksum detects changes against a trusted value. It cannot establish the origin of a file.
- Store the manifest, images, captures and private builds outside the checkout and shared or synced folders. Never send these files to GitHub Actions. Use synthetic fixtures for pull requests.
- Use only a trusted local Docker engine for the portable lab. The guest runs without networking or host directory mounts. The host streams verified image bytes to temporary guest storage. The Docker daemon and host still have access to local data.
- Keep the IDEmu service on loopback. The app expects the local process listening on the configured port to be trustworthy. Do not expose the port to other machines.
- At startup the desktop applications check a fixed public [update notice](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/main/docs/UPDATES.md) over HTTPS. GitHub receives normal connection metadata, including the source IP. The request contains no guest data, filenames, local version or unique identifier. Set `CHAVDER_CIC_OFFLINE=1` to skip it. The app never installs an update automatically.
- If the build, update notice or release page looks suspicious, close the app and report the version and URL privately. Keep the affected lab offline.
