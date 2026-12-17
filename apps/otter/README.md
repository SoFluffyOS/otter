# Otter app

After [initializing the nested submodules](../../README.md#run-otter), run `flutter pub get --enforce-lockfile` from the workspace root, then `flutter run -d windows`, `flutter run -d linux` or `flutter run -d chrome` here. Use `flutter devices` and `flutter run -d DEVICE_ID` to choose an Android test device.

This package owns the platform preference adapter, app lifecycle and native runners. The [desktop module](../../modules/desktop) registers the local apps and bundled samples. Appearance, shortcuts and explicitly saved layouts use device storage when available. Notes live only in memory.

See [setup and controls](../../README.md) and [verification](../../docs/verification.md).
