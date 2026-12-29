# Desktop update notices

The portable desktop, native Mac host and Mac lab each check [one public text file](https://raw.githubusercontent.com/chavder-1st/BMW-CIC-Emulator/main/updates/desktop.txt) on GitHub once at launch. Set `CHAVDER_CIC_OFFLINE=1` before starting the app to skip this request. If the file is unavailable or invalid, startup continues.

Builds made before this feature cannot receive a notice. A required notice takes effect only when the check succeeds. It is not an offline access control.

Only versions older than the announced release show a notice. **Optional** lets users continue with **Later**. **Required** offers the release page or quitting the app. Opening the page uses the browser. The app never downloads, installs or runs a release package.

## Publish or withdraw a notice

The repository owner controls notices through [Desktop update notice](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/notice.yml). Builds, tags and releases do not trigger this workflow.

1. Publish a stable GitHub release such as `v0.4.0`. Attach the three tested archives from the desktop builds. Keep the names `Chavder-CIC-Windows-X64.zip`, `Chavder-CIC-Linux-X64.tar.gz` and `Chavder-CIC-macOS-ARM64.tar.gz`.
2. Under **Actions → Desktop update notice → Run workflow**, select **main**. Choose **optional** or **required** and enter the version without the leading `v`, for example `0.4.0`. Each number takes up to six digits with no leading zeros.
3. Start the workflow. It checks the exact tag, release status, asset names, nonzero sizes and public download links before pushing [the notice](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/main/updates/desktop.txt) to a new `notice/desktop-…` branch. These checks do not verify package contents.
4. Open the pull request linked in the workflow summary. If repository settings prevent automatic creation, use the comparison link in that summary to open it yourself. GitHub may ask a maintainer to [approve the workflow runs](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow).
5. Confirm that only the notice file changes. Check the release, wait for the required tests and merge into `main`. Until then the previous notice stays in effect. Close obsolete proposals to prevent a later merge from reinstating an old notice.

To withdraw a notice, run the workflow on **main** with **off** and a blank version. No release is needed. Merge the resulting pull request after its checks pass. The change applies on the next launch after GitHub's cache refreshes. If a check fails or the branch advances, start a fresh run with the intended inputs. Reruns are disabled.
