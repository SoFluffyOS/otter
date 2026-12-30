# Otter M1 verification

Checked 17 December 2026 with Flutter 3.50.3 stable and Dart 3.14.3 on Windows 11 Pro and Ubuntu 26.04.1 under WSL2. The Android test device was a Pixel 7 running Android 17.

## Delivered scope

| Paths | Change |
| --- | --- |
| `apps/otter/lib` and native runners | Standalone Flutter application with Android, Windows, Linux and web entry points, app branding, safe areas, platform preferences, an Android battery channel and the device storage for Files: Otter's folder, phone storage behind All files access, memory cards, home, known folders and drives, and opening files in other apps |
| `modules/desktop` | Local Files, Notes and Settings configuration, the file workspace and its saved pins, bundled documents for the web, editable copies, About and storage status, storage notices, battery polling, view model and persistence adapter |
| `packages/fluffy_desktop` and `.gitmodules` | Local sibling dependency pinned to `3fb8285` with the notification panel and battery status |
| `apps/otter/test`, `modules/desktop/test`, `apps/otter/integration_test` | Storage, navigation, state, keyboard, compact layout and device tests |
| `scripts/` | Locked Pub resolution, UI and screenshot checks, formatting, analysis, tests, optional builds and an on-device Android test |

Otter and the shared desktop are independent Pub workspaces. Both use sofluffy_ui from `develop` at `6c019502361c57d53953395e30bf146ced9d3d18` and Lucide icons. The scripts check all member sources and tests, including the integration test, for prohibited UI imports. Otter has its own application provider and document assets. The simulated paired host belongs to the [playground](../packages/fluffy_desktop/examples/playground/README.md).

## Reproducible checks

For a fresh local Windows checkout, use an empty target directory. The file transport option is limited to this clone of the trusted repositories.

```powershell
git -c protocol.file.allow=always clone --recurse-submodules D:/Projects/otter otter-windows-check
Set-Location otter-windows-check
git submodule status --recursive
./scripts/check.ps1 -Shared -Offline -BuildApk -BuildWeb -BuildWindows
```

For Linux use a separate checkout on a Linux filesystem. This keeps the platform-specific generated files separate.

```sh
git -c protocol.file.allow=always clone --recurse-submodules /mnt/d/Projects/otter "$HOME/otter-linux-check"
cd "$HOME/otter-linux-check"
./scripts/check.sh --shared --offline --build-linux --build-web
```

Omit the offline flag on first setup if packages have yet to be cached. The checks ran with the SDK, package cache and native toolchains available. The app can run offline after setup.

| Check | Observed result |
| --- | --- |
| Windows and WSL workspace checks | Dependency resolution, formatting and fatal-info analysis passed for both workspaces |
| Shared core, design, window manager, shell and playground | 11 + 8 + 21 + 49 + 14 tests passed. See [shared results](../packages/fluffy_desktop/VERIFICATION.md) |
| Otter desktop module and app | 9 + 11 tests passed, including storage failures and their notices, battery polling, layout restoration, license search after resizing, pins in Files surviving a restart, the All files access flow through a fake channel, memory cards coming and going, and home and drives on this PC |
| Combined automated suite | **119 tests passed on Windows** for the notification change. The earlier 103-test suite also passed under WSL. The device test below runs separately |
| Native releases | Windows x64 and Linux x64 bundles built for Otter and the two-host playground |
| Web releases | Both built with local renderer assets. Headless Chrome loaded the bundles over loopback with external requests blocked |
| Android | Built a debug APK and an ARM64 release-mode APK. The preview uses local debug signing |

### End-to-end test

Run from `apps/otter` with a graphical session on the selected platform.

```sh
flutter test --no-pub -d windows integration_test/desktop_test.dart
flutter test --no-pub -d linux integration_test/desktop_test.dart
```

The [same test](../apps/otter/integration_test/desktop_test.dart) passed on Windows, Linux and the Pixel 7. It opens the real platform preferences adapter for reading, then uses temporary storage for the test session. It edits a draft, minimizes and restores it, opens a bundled document, creates an editable copy, finds a shortcut and rebinds the launcher. Key events in this test come from Flutter's test framework.

The Linux run used a private X display with Mesa software rendering. The release binaries were also exercised with X keyboard and pointer events. The original draft survived minimize, restore and maximize. After changing theme, accent and wallpaper, a process restart retained those settings and cleared the draft. The paired demo switched hosts, searched its own file tree and recovered from disconnection.

### Pixel 7

Use a dedicated, authorized Android device. Save anything you need before running the test. It temporarily replaces `dev.sofluffy.otter`, which clears in-memory drafts. It keeps package data, including preferences. With one device connected, run this from the Otter root in PowerShell.

```powershell
$device = adb get-serialno
./scripts/test-android.ps1 -Device $device
```

The host-driven test timed out connecting to the Dart VM service over USB. The [device script](../scripts/test-android.ps1) runs the same test entry point directly on the phone. It builds a release first, builds the test with `flutter build apk --debug --target-platform android-arm64 --target integration_test/desktop_test.dart` on the Pixel, then rebuilds the normal debug app. It installs the test with `adb install -r`, reads the result from that process’s log and reinstalls the regular preview in a `finally` block. The on-device run passed twice, including once through the PowerShell script. If USB disconnects, the recovery commands below restore the ordinary app from `apps/otter`.

```powershell
flutter build apk --release --target-platform android-arm64
adb -s $device install -r build/app/outputs/flutter-apk/app-release.apk
adb -s $device shell am start -W -n dev.sofluffy.otter/.MainActivity
```

Keep the normal Pub step on the release build. A release attempt with `--no-pub` immediately after a debug test reused a generated registration for the test-only plugin. The standard release command regenerated the registration correctly. The targeted build filters the native plugin libraries to match the Flutter engine. Before filtering, plugin libraries advertised two extra architectures without a matching engine. `aapt dump badging` now reports only `arm64-v8a` for this build. `apksigner verify` passed and the manifest has no Internet permission.

On the phone screen, ADB taps and text exercised the real soft keyboard, file filtering, opening Files while editing, previewing a bundled document, editing a copy, undo, theme and accent changes and the touch shortcut picker. A restart retained the chosen theme and binding and discarded draft text. The default preferences were restored. The regular release preview was then checked for filtering, read-only preview, app info and font attribution and left open on a blank note. No device settings were changed.

Android's accessibility tree initially exposed the dock's names and actions separately. The revised release reported a named button for each app, the selected Notes window with its minimize action, a named editor and the About Otter button. After overlapping windows exposed duplicate controls, the shell began limiting assistive input to the front window. The dock switches access to another window. The editable field now announces a tap action. The shortcut picker respects the status bar and the first and last choices are reachable. The controls were checked with `adb exec-out uiautomator dump /dev/tty` while Otter was in the foreground. In Chrome with web accessibility enabled, the search fields accept typing and keep their names after filtering. Remapping the launcher through Settings worked on both web builds. Actual screen reader speech has not been tested.

## Visual and interaction checks

<img src="launcher.webp" width="320" alt="Otter launcher on a compact light desktop">

The compact launcher is a WebP capture after switching to light mode, resizing and reloading in Chrome. The [wide desktop](desktop.webp) shows the standalone host. Headless browser checks also covered a settings reload, a crowded desktop, the launcher, modal menu dismissal, snapping, the simulated viewer and disconnection. Native and widget tests caught focus loss when opening Files, a keyboard-constrained window height, a menu competing for focus and gradient precision artifacts. These paths were corrected and rechecked. The license list now keeps its header scrollable in short windows. A regression test resizes it to 320 × 160 and checks that Close remains reachable. Package search prioritizes exact names and keeps every matching notice intact. On the Pixel 7, an updated debug build showed the notification panel with the battery at 100 % and charging over USB, which matched `dumpsys battery`.

## Limits and next work

- File previews live in memory, and so do notes in a browser. Elsewhere notes are text files. Files works on real storage. On the Pixel 7 the access flow was checked up to Android's All files access page, which opened for Otter. Access was left off, so the phone's own files were never listed. Writes to shared phone storage are covered by tests on the same local source the desktop uses. On Windows a debug build listed the home folder as Explorer does, hidden items included, and named the drives by volume label. Otter keeps notes, preferences and explicitly saved layout metadata, and nothing else. The Android package name is `dev.sofluffy.otter`. Distribution signing and publication are outside this preview.
- Physical keyboard and mouse operation on Android remains unverified. Synthetic ADB modifier combinations did not reproduce a hardware keyboard reliably. Real external-display output, touchpad routing, live pairing and streaming require later work.
- **M2** is an opt-in Ferret adapter for a real, authorized paired file source and supported stream with rollback. The existing app remains unchanged.
- **M3** covers independent phone controls and desktop output on suitable physical Android display hardware, including connection, removal, scaling, lock and session recovery.
- **M4** evaluates an optional local Linux runtime on Android. The WSL results above verify the Linux desktop build only.
