# Otter

An Android-first desktop preview in Flutter. The phone can run its own **Notes**, **Files** and **Settings** offline on one screen. The same app runs in a window on Windows or Linux and in a browser.

## Run Otter

Use Flutter 3.50.3 with Dart 3.14.3 and the toolchain for your target. The local Git repositories are siblings at `D:\Projects\otter`, `D:\Projects\fluffy_desktop` and `D:\Projects\proot`. The checkouts in `packages/fluffy_desktop` and `third_party/proot` pin a commit in each sibling. Fluffy Desktop includes the [sofluffy_ui](https://github.com/SoFluffyOS/sofluffy_ui) kit as a nested submodule from `develop`, and the [fluffy_file_tree](https://github.com/SoFluffyOS/fluffy_file_tree) package from `main`. Otter uses the kit and Lucide icons throughout.

For this **trusted local** checkout, initialize both levels of submodules. The local file transport option applies to this command only. The first setup may need a connection to fetch the design kit and packages.

```powershell
Set-Location D:\Projects\otter
git -c protocol.file.allow=always submodule update --init --recursive
git submodule status --recursive
flutter pub get --enforce-lockfile
Set-Location apps/otter
flutter devices
```

With one authorized Android device attached, run the following in `apps/otter`.

```powershell
$device = adb get-serialno
flutter run -d $device
```

For a desktop or browser preview use `flutter run -d windows`, `flutter run -d linux` or `flutter run -d chrome` in the app directory. For WSL, use a Linux checkout with a Linux Flutter SDK. Windows and Linux generate different tool paths.

## Try the desktop

- Start a draft in Notes. The first line becomes a heading. Use the plus button for a second note. Undo, redo and text size apply to the current draft.
- Open **Files**. On Android it shows Otter's own folder at once, and the phone's storage and memory cards after you select **Allow access** and turn on All files access for Otter. On Windows and Linux it shows your home folder, its usual folders and every drive. Tabs, copy, move, rename, trash with undo, a preview and **Edit a copy** for text work offline. Other files open in the app the system picks. In a browser, Files shows read-only samples that ship with the app.
- Select the active dock icon to minimize and select it again to restore. The draft stays in memory. **Closing a note or ending the app discards its text.** On Android, Back dismisses the launcher or minimizes the front window when the keyboard is out of the way.
- Drag by the title bar. Move to an edge to preview a snap, double-click the title to maximize, or use the ellipsis. Right-click and long-press menus work on the wallpaper, window headers and dock. Use the small bottom handle to reveal a hidden dock.
- Open **Settings → Shortcuts**. Search for a command or its current chord. Record a new one or select **Choose shortcut** with touch. Conflicts and reserved keys are checked before applying a change. Profiles retain independent overrides. Files' own commands, such as New tab, Rename and Back, are listed under **Files** and take any chord except typing, editing and system keys. A command can have several shortcuts, and **Move it here** takes a chord from the command that has it. Desktop commands take any chord with Ctrl or Alt, and function keys, except typing, text editing and the system's keys. If a profile switch leaves one chord on two commands, a banner at the top of the page names them.
- In Settings a changed setting carries a mark at its left edge. Select the mark to put that one setting back, or use **Reset** at the end of a page. Search for `modified` to list everything you changed.
- To use a photo as the wallpaper, open **Settings → Appearance** and select **Picture**, which opens the photo picker on Android, or select a picture in Files and choose **Set as wallpaper**. **Fill** crops it to the screen and **Fit** shows all of it. Otter keeps a copy in its own folder, so the picture stays after the original is moved.
- Select the bell or press Ctrl + Shift + O for notifications. Otter posts one there when settings can only last for the session or a change could not be saved, with **Try again** for a failed save. On Android the panel also shows the phone's battery. On a wide display the battery shows in the dock too.
- Open **Terminal** from the launcher to run commands with the device's own tools: Android's shell and toybox on the phone, `sh` on Linux, the command prompt on Windows. It starts in Otter's folder on the phone and your home folder on a computer. `cd` and `clear` work as usual, Up and Down recall earlier commands, and Ctrl + C stops one. Programs that ask for typed input aren't supported yet. A browser has no Terminal.
- Where Otter can run PRoot, **Settings → Linux** installs Debian 13 for the Terminal. Android builds include PRoot from [third_party/proot](third_party/proot), which has its source and the script that builds it. On Linux it needs `proot` on the PATH. Select **Check download size** to see what it takes, about 32 MB to download and 120 MB on the device, then **Install Debian**. Otter fetches Debian's own packages from deb.debian.org, checks each one against Debian's checksums, and sets them up with progress and **Cancel**. Terminals opened afterwards run in Debian, where `apt` installs more programs. **Terminal uses** switches new Terminals back to the device's own tools. **Remove Debian** deletes everything in it. Shared storage isn't visible inside Debian.
- Use **Settings → Dock & windows → Save layout** to keep open apps and window positions. Turn on **Open saved layout at startup** to reopen them. An existing draft survives rearrangement. Reopening a closed note starts a fresh draft.

### Use an external monitor

On a phone that lets apps open on another display (desktop mode, or **Force desktop mode** in Developer options), plug in a monitor and Otter opens its desktop there by itself. The phone becomes a touchpad with a keyboard.

- Slide one finger to move the pointer and tap to click. Tap, then touch again and slide, to drag. Two fingers scroll. A two-finger tap or a hold right-clicks, and a three-finger tap middle-clicks.
- Select the keyboard button to type on the monitor. Enter and Backspace work as on a hardware keyboard.
- **Settings → Monitor**, on either screen, sets the touchpad speed, natural scrolling and tap to click. With tap to click off, the touchpad shows Click and Right-click buttons. Turn off **Open on an attached monitor** to keep Otter on the phone.
- If the phone only mirrors its screen, Otter says so and stays on the phone. When the monitor is unplugged, its windows wait and come back when you plug it in again.

To try it without a monitor, turn on a simulated display with `adb shell settings put global overlay_display_devices 1280x720/213` and restore it with `adb shell settings put global overlay_display_devices null`. What was checked, and how, is in [docs/monitor-verification.md](docs/monitor-verification.md).

| Default action | Standard shortcut |
| --- | --- |
| Search apps | Ctrl + Shift + L |
| Notifications | Ctrl + Shift + O |
| Settings | Ctrl + , |
| Search Files or Settings | Ctrl + F |
| Next or previous window | Ctrl + Shift + Y or E |
| Close | Ctrl + Shift + K |
| Minimize, maximize or restore | Ctrl + Shift + 2, 8 or 5 |
| Left or right half | Ctrl + Shift + H or M |

The [full keymap](packages/fluffy_desktop/README.md#using-the-desktop) includes the Navigation profile and corner snapping. OS and browser shortcuts may take precedence.

## Project structure

| Path | Depends on | Owns |
| --- | --- | --- |
| [apps/otter](apps/otter) | Desktop module, Fluffy Desktop facade, `shared_preferences` | Flutter entry point, preferences and battery adapters, lifecycle, branding and runners |
| [modules/desktop](modules/desktop) | Fluffy Desktop facade, sofluffy_ui, Lucide | View model, local app factories, document assets, preferences, layout adapter, notices, battery status, tray and About dialog |
| [modules/runtime](modules/runtime) | Fluffy Desktop facade, sofluffy_ui, Lucide, `archive`, `crypto` | The `LinuxRuntime` adapter the Terminal runs commands through, the device's own tools and Debian under PRoot behind it, the Debian installer, the Linux settings page, and the Terminal's view model and page |
| [modules/monitor](modules/monitor) | Fluffy Desktop facade, `otter_display`, sofluffy_ui, Lucide | The monitor's own engine, the touchpad page, pointer and text input sent to the monitor, the Monitor settings page and notices |
| [packages/otter_display](packages/otter_display) | Flutter (Android plugin, Pigeon) | Finding attached displays, opening Otter's monitor activity on one and passing messages between the phone and monitor engines |
| [packages/fluffy_desktop](packages/fluffy_desktop) | Independent Pub workspace | Pure Dart core, design, window manager, public shell and the two-host playground |
| [third_party/proot](third_party/proot) | Android NDK, to rebuild | PRoot and talloc sources, their build script and the `libproot.so` builds the Android app ships |
| [scripts](scripts) | Flutter, Dart, selected target SDKs | Reproducible checks and optional builds |

Otter imports the public facade directly. The example application and its providers stay in the shared repository. The two Pub workspaces resolve separately. The app reads and writes only `desktop.preferences`, `desktop.layout` and `desktop.files` (pinned folders and view settings) through its preferences adapter. Saved layout metadata excludes note text, previews, resources, credentials and process or native handles. A failed read falls back to temporary storage for that session. Open the Otter badge or the notification to check storage status or retry a failed write. On Android, Files asks for All files access (`MANAGE_EXTERNAL_STORAGE`, or storage permission before Android 11) only when you select **Allow access**, and checks again whenever Otter returns to the front. It hands a file to another app through a private `FileProvider`. Trashed phone files go to Otter's media folder, so uninstalling Otter empties that trash. The activity reads the battery from the system's sticky broadcast, which needs no permission. Other platforms show no battery. Under **Licenses**, search by package name to find a bundled notice, such as the Inter font license.

### Run both demo hosts

This standalone playground switches between its own local Otter configuration and a simulated Ferret session. The paired file tree, device display and connection controls are offline examples. The existing Ferret app is unchanged.

```powershell
Set-Location D:\Projects\fluffy_desktop
git submodule update --init --recursive
flutter pub get --enforce-lockfile
Set-Location examples/playground
flutter run -d windows
```

See [consumer examples and migration](packages/fluffy_desktop/README.md) and [playground exercises](packages/fluffy_desktop/examples/playground/README.md).

## Checks and builds

Run from the Otter root. With no switches the scripts verify locked dependencies, check formatting, run static analysis and test both Otter members. They reject Material and Cupertino UI dependencies and require WebP screenshots in `docs/`. `-Shared` or `--shared` also checks the pinned shared workspace. Add `-Offline` or `--offline` to use cached Pub dependencies. Native build tools can require their own caches.

```powershell
./scripts/check.ps1 -Shared -BuildApk -BuildWeb -BuildWindows
```

```sh
./scripts/check.sh --shared --build-linux --build-web
```

| Build | Output under `apps/otter/build` |
| --- | --- |
| Android debug preview | `app/outputs/flutter-apk/app-debug.apk` |
| Windows x64 | `windows/x64/runner/Release/otter.exe` |
| Linux x64 | `linux/x64/release/bundle/otter` |
| Self-contained web release | `web/` |

Keep the adjacent libraries and data with a native executable. Serve the web directory over HTTP, for example with `py -3 -m http.server 8080 --bind 127.0.0.1 --directory apps/otter/build/web` from the root on Windows. On Linux use `python3` in place of `py -3`. Visit [the local preview](http://127.0.0.1:8080/).

The [device test](apps/otter/integration_test/desktop_test.dart) runs in a real Flutter engine. From `apps/otter` run `flutter test --no-pub -d windows integration_test/desktop_test.dart` or substitute `linux`. For a dedicated Android test device, the separate [phone test](docs/verification.md#pixel-7) installs a test build and restores the regular preview. This closes any in-memory drafts. The [verification report](docs/verification.md) also describes release builds and limitations.

### Update the shared pin

Make and commit shared changes in the sibling repository. From the Otter root, fetch the sibling, select the reviewed commit and run the checks before recording the new gitlink. The following uses the current local sibling commit.

```powershell
$revision = git -C ../fluffy_desktop rev-parse HEAD
git -C packages/fluffy_desktop fetch --no-recurse-submodules origin
git -C packages/fluffy_desktop switch --detach $revision
git -C packages/fluffy_desktop submodule update --init --recursive
./scripts/check.ps1 -Shared
git add packages/fluffy_desktop
```

The relative submodule URL resolves against Otter’s origin. In a fresh clone from a hosted origin, set `git config submodule.packages/fluffy_desktop.url D:/Projects/fluffy_desktop` and `git config submodule.third_party/proot.url D:/Projects/proot` before the first update to work from the local siblings. No remote publication is needed. The [verification report](docs/verification.md) describes the boundary between the single-screen preview and later paired-device and external-display work.

## License

Otter is free software under the [GNU General Public License, version 3](LICENSE). The fonts, icons and packages it includes keep their own licenses. Search for them under **About → Licenses** in the app.
