<p align="center">
  <img src="apps/otter/assets/otter.png" alt="Otter" width="128" height="128">
</p>

<h1 align="center">Otter: Pocket Desktop</h1>

<p align="center">
  <b>A desktop in your pocket. Windows, files and a real Linux, on your phone, offline.</b>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0"></a>
  <a href="https://github.com/sponsors/simonpham"><img src="https://img.shields.io/badge/sponsor-%E2%9D%A4-db61a2" alt="Sponsor"></a>
</p>

<p align="center">
  English | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/SoFluffyOS/otter/issues/1"><img src="https://github.com/user-attachments/assets/79ac1ca0-7e4c-42b3-89b1-bc61f822d53b" alt="Otter's desktop on a Pixel 7: Lumide and GIMP from Linux, Paint and Command Prompt from Windows, and Android's own Settings, each in a window" width="100%"></a>
</p>

Hi folks 👋

Your phone is as fast as a laptop from a few years ago, and it still gives you one app at a time. Plug it into a monitor and most phones just mirror a giant phone.

**Otter** turns an Android phone into a desktop: overlapping windows, a dock, a file manager, a terminal and Debian Linux, on the phone's own screen or on a monitor you plug in. The same app runs in a window on Windows and Linux, and in a browser.

- 🪟 **A real desktop.** Windows you drag, snap and resize, a dock, a launcher, notifications and keyboard shortcuts.
- 🐧 **Linux inside.** Install Debian in about a minute, then `apt install` what you need. No root.
- 🙅 **Works offline. No account. No telemetry.** Otter goes online to fetch Debian or Windows when you ask for it, and once a day to see whether a newer Otter is out. You can turn that off.

> 🧪 **Status: the first beta.** Expect rough edges, most of all in Windows programs and Android apps. It's tested on a Pixel 7.

📸 **[See the screenshots](https://github.com/SoFluffyOS/otter/issues/1)** · 🔨 **[What I'm working on](https://github.com/SoFluffyOS/otter/issues?q=is%3Aissue+is%3Aopen+label%3Awip)** · 🗺️ **[What comes next](https://github.com/SoFluffyOS/otter/issues)**

## 📦 Install

Get the newest build from **[Releases](https://github.com/SoFluffyOS/otter/releases)**.

- **Android** 7 or later, on a 64-bit ARM phone: open `Otter-android.apk` on the phone, and allow your browser or file manager to install apps when Android asks.
- **Windows**: unzip and run `otter.exe`. It isn't signed, so Windows may warn you first.
- **Linux**: unpack the tarball and run `otter`.

`SHA256SUMS` beside them has their checksums.

Once a day Otter looks for a newer version, and tells you among its notifications. **Settings → Updates** shows what's new. On Android it installs it too, over the old one, so your notes, files and settings stay. On Windows and Linux it leads you to the download page.

## ✨ What you can do

### 🪟 The desktop

- Drag a window by its title bar. Move it to an edge to snap it, double-click the title to maximize, or use the **…** menu. Drag the line between two windows side by side and both change size. On a wide screen, the bottom edge places three in a row.
- Windows are rounded islands on glass, with corners that nest like on a Mac. Pick the corner radius, the spacing, or turn off glass and islands in **Settings → Appearance**.
- The dock shows a dot under each open app. Slide **Open app mark** to grow the active app's dot into a bar.
- Select the active app in the dock to minimize it, and again to bring it back. Right-click or long-press the wallpaper, a title bar or the dock for more.
- Hide the dock and bring it back with the small handle at the bottom.
- Keep a task per desktop: choose **New desktop** in the wallpaper's menu, or **Move to a new desktop** in a window's **…** menu. With two or more, the number in the dock goes to another desktop, adds one or closes this one.
- Keep a video or a calculator in front while you work in another window: **Keep on top** in its **…** menu.
- With the on-screen keyboard up, floating windows shrink and keep their gaps instead of sliding under it.
- Use a photo as the wallpaper: **Settings → Appearance → Picture**, or **Set as wallpaper** on a picture in Files. **Fill** crops it to the screen, **Fit** shows all of it.
- Want another one on the monitor? Turn on **Settings → Monitor → Different wallpaper on the monitor**, then choose it there.
- **Settings → Dock & windows → Save layout** keeps your open apps and where they sit. Turn on **Open saved layout at startup** to get them back.

### 📁 Files

- Your phone's storage and memory cards, once you select **Allow access** and turn on All files access for Otter. On Windows and Linux, your home folder, its usual folders and every drive.
- Tabs, copy, move, rename, and trash with undo.
- **Ctrl + F** searches the open folder and the ones inside it.
- Double-click a ZIP, 7z, `.tar.gz` or `.tar.xz` file to unpack it beside itself. **Compress to ZIP file** in the menu of what you selected makes one.
- A preview. Text and code open in Notes, which writes what you change into the file itself. Other files open in the app the system picks.
- **Share…** in the menu of your selected files sends them to another Android app. **Open with → Android app…** opens one there.
- In a browser, Files shows read-only samples.

### 📝 Notes

- The first line of a note becomes its heading. The plus button starts another one.
- Undo, redo and text size work on the note in front.
- Notes are saved as you type. The next time you open Notes, the last one is there, and the button with two pages has the others.
- Each note is a text file named after its first line: in **Files → Otter → Notes** on a phone, and in **Otter Notes** in your documents on Windows and Linux. Opening one in Files opens it in Notes.
- On a phone, uninstalling Otter removes them, so copy the ones you want to keep to the phone's storage first. **Settings → Backup** can have Android back them up.
- In a browser, notes live in memory: closing one discards its text.

### 💻 Terminal and Linux

- **Terminal** opens the device's own shell: Android's with toybox on the phone, yours on Linux, the command prompt on Windows.
- Programs that fill the window, such as `vim` and `top`, work, and so do colors and programs that ask for typed input. If the shell ends, **Start again** opens another one in the same window.
- On a touch screen, a row under the Terminal has the keys the on-screen keyboard lacks: Esc, Tab, Ctrl and the arrows. Its last key pastes, or copies while text is selected. Tap Ctrl, then a key, for Ctrl with that key. **ấ** lets the keyboard put letters together, as Vietnamese Telex does. With a mouse, right-click to copy and paste.
- Closing the window ends what runs in it.
- **Settings → Linux** installs Debian 13 for the Terminal. **Check download size** shows what it takes: about 31 MB to download and 145 MB on the device. **Install Debian** fetches Debian's own packages from deb.debian.org, checks each one against Debian's checksums, and sets them up, with progress and **Cancel**. It then gets the security fixes that came out since, a few MB more. **Update Debian** there gets the later ones, for the programs you installed too. On a Pixel 7 it takes about a minute.
- Terminals opened afterwards run in Debian as root, starting in `/root`, where `apt` installs more programs. **Terminal uses** switches new Terminals back to the device's own tools, and **Remove Debian** deletes everything in it.
- **Settings → Linux → 3D on the graphics chip** lets Linux programs draw with OpenGL 3.3 on the phone's own chip. It is off at first: only a Pixel 7 has been tried.
- Chromium, and the chat apps and code editors built on it, refuse to run as root while their sandbox is on, and everything in Debian here is root. **Settings → Linux → Chromium without its sandbox** lets them start. It is off at first, because a harmful web page can then reach whatever Otter can. Firefox starts without it.
- Android closes some of an app's programs when there are more than 32 processes, and a browser alone can take ten. Otter tells you before that, and **Settings → Linux → Android's limit on programs** shows how to turn the limit off.
- Android builds carry PRoot from [third_party/proot](third_party/proot), with its source and the script that builds it. On Linux, Otter needs `proot` on the PATH.
- On Android, Linux programs with windows open as Otter windows, and the ones you install show in the launcher. **Programs with windows → Install libraries** in Settings → Linux installs what most need: GTK, icons, a font, the X server Xwayland for older programs, and PulseAudio, which plays their sound through the phone. **Microphone for Linux programs** there lets them record.
- A program says when it wants text, and the on-screen keyboard opens. X programs can't say so, so a tap doesn't open it: their title bar has a keyboard button instead.
- **Settings → Linux → This device's folders in Debian** has a switch for each of your folders. The ones you turn on show in `/root/Shared`, and programs in Debian can then change and delete what's in them. With Downloads on, browsers in Debian save there. None is on until you say so.
- **Open with** in the menu of a file in Files opens it in a Linux program, such as LibreOffice for a letter.
- Drag files from Files onto a Terminal to type their paths, or onto a Linux program to open or attach them. Debian has to have their folder.
- Notifications from Linux programs show in Otter's notification panel, and so does what your own scripts send with `notify-send` (`apt install libnotify-bin`).
- A web or mail link in a Linux program or the Terminal's tools opens with the phone's apps. A browser you install in Debian and make the default there gets them instead.
- What Linux programs play shows over the notifications, with its cover and buttons. Firefox does this on its own, mpv with `apt install mpv-mpris`. The play and next keys of a keyboard work too.

### 🪟 Windows programs

This part is new and still being tried out. It needs an Android phone with a 64-bit ARM processor and memory pages of 4 KB, and a build with the PocketNT engine from [third_party/pocketnt](third_party/pocketnt), which has its source and the script that builds it.

- **Settings → Windows** downloads the parts it needs of Windows 11 in English from Microsoft's own server (4.5 GB), checks each, and unpacks them as they come. That needs 6.9 GB of free space, and Windows takes about 6.1 GB afterwards. Microsoft's terms apply.
- Keep Otter open meanwhile. **Stop** keeps what was downloaded, and **Continue** goes on from there.
- Windows programs then show in the launcher, and each of their windows is an Otter window. Windows starts with the first one and stops half a minute after the last one closes.
- To install a program, double-click its `.exe` or `.msi` file in Files. **Open with → Windows** opens any other file with the program Windows has for it.
- Your phone's files are on drive D in Windows, and a memory card is on the drive after it, once Otter may use your files. Web links in Windows programs open in the phone's browser.
- A Windows program that lacks a file says which one. If it's part of Microsoft's Visual C++ runtime, as it often is, Otter offers to install that, a download of 26 MB.
- Tap to click, hold to right-click, and slide to scroll or to drag what is under your finger. The keyboard opens where text goes. If it doesn't, **On-screen keyboard** in the window's menu opens it.
- What you copy in Windows is on the device's clipboard at once. Ctrl + V pastes the device's clipboard in Windows.
- A Windows program can read and change Otter's own files and those on drive D, and use the network, so only run programs you trust.

### 🤖 Android apps

The phone's own apps are in the launcher, and open on the phone's screen as from any launcher.

They can open as Otter windows too, each with a title bar and a place in the dock. This part is new, and needs Android 13 or later.

- Android gives no app the right to show another one, so a small helper does it. There are two ways to start it, both in **Settings → Android apps**:
  - **On the phone:** install [Shizuku](https://shizuku.rikka.app), an app that lends other apps the rights the helper needs, and start it by its own steps. Then choose **Use Shizuku** in Otter. From then on Otter starts the helper by itself. After the phone restarts, start Shizuku again.
  - **From a computer:** turn on USB debugging, connect the phone and run the command from the page there. You can unplug the phone afterwards.
- The arrow in a window's title bar goes back, like Android's back gesture, and so does a right-click. **Move to the phone's screen** in the **…** menu opens the app full screen instead.
- Closing the window closes the app. The on-screen keyboard opens inside the app's window.
- **Play touch games with a keyboard and mouse:** choose **Game controls** in the **…** menu, click a button in the game and press the key for it, or start with W A S D for the stick. In a shooter, the key left of 1 takes the mouse to look around, its buttons fire, and Esc gives it back. F12 switches between playing and typing. This needs Android 14 or later. Some online games don't allow this and can block your account for it, so check the game's rules first.
- The helper only listens to Otter, and ends when Otter closes or the phone restarts. Apps that forbid screenshots, such as banking apps, may stay black.

### 🖥️ A monitor

On a phone that lets apps open on another display (desktop mode, or **Force desktop mode** in Developer options), plug in a monitor and Otter's desktop moves there by itself, with every window and program you have open. The phone becomes a touchpad with a keyboard.

- Slide one finger to move the pointer, tap to click. Tap, then touch again and slide, to drag. Two fingers scroll. A two-finger tap or a hold right-clicks, a three-finger tap middle-clicks.
- The keyboard button types on the monitor, into Linux, Windows and Android programs too.
- After a minute without a touch, the phone's screen goes black to save battery and the screen itself. It stays a touchpad: slide to move the pointer, or tap to light it up.
- **Settings → Monitor** sets the touchpad speed, natural scrolling, tap to click and the dark screen. Turn off **Open on an attached monitor** to keep Otter on the phone.
- If the phone only mirrors its screen, Otter says so and stays on the phone.
- Unplug the monitor and its windows move back to the phone, still running. Each screen remembers where they were.

No monitor at hand? Turn on a simulated one with `adb shell settings put global overlay_display_devices 1280x720/213`, and off with `adb shell settings put global overlay_display_devices null`. See [docs/monitor-verification.md](docs/monitor-verification.md).

### ⌨️ Settings and shortcuts

- **Settings → Shortcuts**: search for a command or its keys, record new ones, or **Choose shortcut** with touch. Conflicts and reserved keys are caught before a change applies, and profiles keep their own changes.
- A changed setting carries a mark at its left edge. Select it to put that one setting back, or use **Reset** at the end of a page. Search for `modified` to list everything you changed.
- The bell, or Ctrl + Shift + O, opens notifications. On Android it shows the battery too, has the phone's volume, and its camera saves a picture of the desktop.

| Action | Shortcut |
| --- | --- |
| Search apps | Ctrl + Shift + L |
| Notifications | Ctrl + Shift + O |
| What you copied before (Android) | Ctrl + Alt + Space |
| Take a screenshot (Android) | Ctrl + Shift + F5 |
| Settings | Ctrl + , |
| Search Files or Settings | Ctrl + F |
| Next or previous window | Ctrl + Shift + Y or E |
| Close | Ctrl + Shift + K |
| Minimize, maximize or restore | Ctrl + Shift + 2, 8 or 5 |
| Left or right half | Ctrl + Shift + H or M |
| Previous or next desktop | Ctrl + Shift + [ or ] |
| Take the window to the previous or next desktop | Ctrl + Alt + Shift + Page Up or Page Down |

The [full keymap](packages/fluffy_desktop/docs/using.md) has the Navigation profile and corner snapping. The system's and the browser's shortcuts may come first.

## 💻 Platforms

| Platform | How it runs | Good to know |
|---|---|---|
| 🤖 **Android** | Full-screen app, and its desktop moves to an attached monitor | Files asks for All files access only when you select **Allow access**. |
| 🪟 **Windows** | App in a window | Terminal uses the command prompt. No Linux yet. |
| 🐧 **Linux** | App in a window | Settings → Linux works with `proot` installed. |
| 🌐 **Browser** | Web app | Files shows samples, and there's no Terminal. |

## 🔒 Privacy

Otter works offline. It goes online when you ask: to fetch Debian from deb.debian.org or Windows from Microsoft, and for what you run in the Terminal or in Windows. The one thing it does by itself is ask GitHub once a day for the newest version of Otter, starting a day after you first open it. GitHub sees your internet address, as any website does, and nothing else about you. **Settings → Updates → Check for updates** turns that off. There's no account, no analytics and no crash reporting.

It keeps your notes, settings, window layout, pinned folders and view settings on the device. On Android, **Settings → Backup → Back up notes and settings** lets Android copy those to your Google Account, or straight to a new phone. It's off until you turn it on, and Debian, Windows and your other files always stay out. A saved layout never holds note text, previews or credentials. If storage fails, Otter keeps your changes for that session and says so, with **Try again**.

On Android, Files hands a file to another app through a private `FileProvider`. Trashed phone files go to Otter's media folder, so uninstalling Otter empties that trash. The battery comes from the system's broadcast, which needs no permission.

Otter never uses the microphone unless you turn on **Settings → Linux → Microphone for Linux programs**, and Android asks you then. Otter opens it only while a Linux program records, shows a notification for as long, and passes the sound on to Debian and keeps none of it.

## 🛠️ Build from source

You need Flutter 3.50.3 or later (Dart 3.14.3) and the toolchain for your target.

```bash
git clone --recurse-submodules https://github.com/SoFluffyOS/otter.git
cd otter
flutter pub get --enforce-lockfile
./scripts/check.sh --shared        # format, analyze and test Otter and Fluffy Desktop
cd apps/otter && flutter run -d <device>   # an Android phone, windows, linux or chrome
```

On Windows, use `./scripts/check.ps1 -Shared`. Already cloned without the submodules? Run `git submodule update --init --recursive`.

The check scripts build too:

```bash
./scripts/check.sh --shared --build-linux --build-web
./scripts/check.ps1 -Shared -BuildApk -BuildWeb -BuildWindows
```

| Build | Output under `apps/otter/build` |
| --- | --- |
| Android | `app/outputs/flutter-apk/app-debug.apk` |
| Windows x64 | `windows/x64/runner/Release/otter.exe` |
| Linux x64 | `linux/x64/release/bundle/otter` |
| Web | `web/`, served over HTTP |

The [device test](apps/otter/integration_test/desktop_test.dart) runs in a real Flutter engine: `flutter test --no-pub -d windows integration_test/desktop_test.dart` from `apps/otter`, or `-d linux`. The [phone test](docs/verification.md#pixel-7) installs a test build on a spare Android device. The [verification report](docs/verification.md) lists what was checked and what's still open.

### 🧭 Project structure

| Path | What it holds |
| --- | --- |
| [apps/otter](apps/otter) | Entry point, preferences and battery adapters, lifecycle, branding, platform folders |
| [modules/android_apps](modules/android_apps) | The phone's apps in Otter windows, through a helper that Shizuku or a computer starts, and Settings → Android apps |
| [modules/desktop](modules/desktop) | The desktop's view model, the local apps (Notes, Files, Settings), layout, notices, the About dialog |
| [modules/runtime](modules/runtime) | The Terminal, the device's own tools and Debian under PRoot, the Debian installer and Settings → Linux |
| [modules/linux_apps](modules/linux_apps) | Linux programs with windows: Otter's Wayland compositor, and a window manager for X11 programs under Xwayland |
| [modules/updates](modules/updates) | Tells you about a new version of Otter, downloads and checks it, and Settings → Updates |
| [modules/windows_apps](modules/windows_apps) | Windows programs with windows: the link to the PocketNT engine, the Windows installer and Settings → Windows |
| [modules/monitor](modules/monitor) | The monitor's desktop, the touchpad, input sent to the monitor and Settings → Monitor |
| [packages/otter_display](packages/otter_display) | Android plugin: finds displays, opens Otter on one, and passes messages between the two screens |
| [packages/otter_install](packages/otter_install) | What installers share: downloads that go on where they stopped, cancelling, free space, and the install panel in Settings |
| [packages/otter_pictures](packages/otter_pictures) | Shows programs' pictures on Android without a copy through Dart |
| [packages/otter_programs](packages/otter_programs) | What programs from another system share: the window that waits for a program, and typing with a phone's keyboard |
| [packages/fluffy_desktop](packages/fluffy_desktop) | The desktop shell (submodule): windows, dock, launcher, Settings, Files and the design system |
| [packages/wayland_server](packages/wayland_server) | The Wayland protocol in pure Dart (submodule) |
| [third_party/proot](third_party/proot) | PRoot and talloc sources, their build script and the builds the Android app ships |
| [third_party/virglrenderer](third_party/virglrenderer) | virglrenderer, which draws 3D for Linux programs on the graphics chip: its source, changes, build script and the builds the Android app ships |
| [third_party/pocketnt](third_party/pocketnt) | The PocketNT engine for Windows programs: its source, build script and the builds the Android app ships |

Dependencies point one way: apps, then modules, then packages. [AGENTS.md](AGENTS.md) has the conventions and the design rules.

### 🔗 Update Fluffy Desktop

Commit the change in Fluffy Desktop first, then move Otter's pin to it and check both:

```bash
git -C packages/fluffy_desktop fetch origin
git -C packages/fluffy_desktop switch --detach <commit>
git -C packages/fluffy_desktop submodule update --init --recursive
./scripts/check.sh --shared
git add packages/fluffy_desktop
```

## 🤝 Contributing

Bug reports and ideas are welcome: [open an issue](https://github.com/SoFluffyOS/otter/issues/new/choose). The backlog is in the [issues](https://github.com/SoFluffyOS/otter/issues) too, and what's being worked on carries the **wip** label. For code, start with [CONTRIBUTING.md](CONTRIBUTING.md).

Found a security problem? Please report it privately: see [SECURITY.md](SECURITY.md).

## ❤️ Sponsor

Otter is free. If you like where it's going, you can [sponsor me on GitHub](https://github.com/sponsors/simonpham) ❤️

## 📜 License

Otter is [GPL-3.0](LICENSE). The fonts, icons, PRoot, PocketNT and the packages it includes keep their own licenses: find them under **About Otter → Licenses** in the app.

## Happy Coding 🦦
