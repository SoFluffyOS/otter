# Otter preview verification

Tested December 16–17, 2026 with Flutter 3.50.3 stable and Dart 3.14.3.

The first milestone proves desktop reuse. It uses the standalone Flutter shell and the local playground configuration as the Android front end. The actual Ferret application remains unchanged.

## Checks

| Command or exercise | Result |
| --- | --- |
| `./scripts/check.ps1 -Shared -BuildApk` | Dependency resolution, formatting, static analysis, 15 shared tests and 1 Otter test passed. Generated the release web playground and debug APK |
| `flutter build windows --release --no-pub` in the sibling playground after resolution | Windows bundle built |
| Local web bundle via Ubuntu 26.04 WSL2, Chrome headless | Rendered Files, Notes and the dock at 1280 × 800 |
| `adb install -r apps/otter/build/app/outputs/flutter-apk/app-debug.apk` | Installed the debug preview on the connected Pixel 7 running Android 17 |
| `adb shell am start -n dev.sofluffy.otter/.MainActivity` | Foregrounded the local preview on the phone screen |

The phone check used ADB taps and text. Verified the keyboard appearing during editing, dismissing when Files opens and returning to the retained draft. Opened Documents and previewed Ideas.txt. Minimized Notes, restored it and continued editing. Closed the test draft. No device settings were changed.

Testing found a Future returned from the file browser's state update, and an editor focus issue when opening and restoring windows. The playground regression tests now verify navigation and focus transitions. See [shared results](../packages/fluffy_desktop/VERIFICATION.md).

![Desktop playground in Linux Chrome](desktop.png)

## Scope and next work

The preview runs on one display. It uses in-memory files, notes, settings and layouts. The paired-device tree and viewer in the playground are simulated. No account or services are required. This debug APK has no production signing configuration.

- M2 integrates a real Ferret file browser and supported stream behind an opt-in route. Validate the existing authentication, transport and input semantics first.
- M3 replaces this Otter preview entry point with a phone controller and a separate desktop engine on a supported secondary display. Verify external display launch, independent input, lock and removal on suitable hardware.
- M4 evaluates a local Linux runtime separately. The Linux Chrome check tests the web shell only.

No native external display output, remote pairing, OS input injection or Android-hosted Linux workload was tested.
