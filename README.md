# Otter

Otter is an Android-first desktop project. The current milestone runs an offline, single-screen preview with an editable Notes app, a sample file tree, window management and per-session settings. An external monitor and companion touchpad are future work.

## Run the preview

Use Flutter 3.50.3 with Dart 3.14.3. These local repositories live side by side. The app consumes a pinned checkout in `packages/fluffy_desktop`. No remote repository is required.

```powershell
Set-Location D:\Projects\otter
# Only needed after a fresh clone of this trusted local checkout
git -c protocol.file.allow=always submodule update --init --recursive
flutter pub get
Set-Location apps/otter
flutter devices
flutter run -d 'device-id'
```

Replace the device ID with the ID from Flutter on your machine. For a browser preview use `flutter run -d chrome`. The debug APK is at `apps/otter/build/app/outputs/flutter-apk/app-debug.apk` after a build.

## Workspaces

| Path | Role |
| --- | --- |
| apps/otter | Android and web entry points for the local preview |
| packages/fluffy_desktop | Git submodule pinned to a commit in the sibling repository |
| D:\Projects\fluffy_desktop | Independent Flutter workspace, shell packages, Windows and web playground |
| scripts/check.ps1 | Otter checks with optional shared checks and Android build |

The first milestone deliberately uses the playground's local configuration. The app imports that example through a path dependency. The parent Pub workspace includes only the Otter app. The submodule resolves as an independent workspace and its public facade hides internal package structure.

Run from the Otter root

```powershell
./scripts/check.ps1 -Shared -BuildApk
git submodule status
```

This resolves dependencies, checks formatting and analysis, tests every member and builds the web playground and debug APK. To run both hosts in one session

```powershell
Set-Location D:\Projects\fluffy_desktop
flutter pub get
Set-Location examples/playground
flutter run -d windows
```

For local development, commit shared changes in the sibling first. In the submodule fetch the local origin, check out the desired commit, rerun both sets of checks and stage the updated gitlink in Otter. The relative URL assumes adjacent repositories. Publish neither checkout until remote hosting and licensing have been chosen.

See [Fluffy Desktop](packages/fluffy_desktop/README.md) for shortcuts, integration contracts and manual scenarios. [Verification and next steps](docs/verification.md) records what has been tested.
