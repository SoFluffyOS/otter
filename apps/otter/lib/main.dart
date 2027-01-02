import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/android_game_files.dart';
import 'package:otter/wiring/file_game_layouts.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_android_apps/otter_android_apps.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_monitor/otter_monitor.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await BrowserContextMenu.disableContextMenu();
  }

  final storage = await DesktopStorage.open(PlatformPreferences());
  final files = await loadPlatformFiles();
  final volume = await PlatformVolume.forPlatform();
  final screenshots = await Screenshots.forPlatform();
  final displays = DisplayService.forPlatform();
  final linux = await locateLinux();
  final windows = await locateWindows();
  _registerLicenses(linux: linux != null, windows: windows != null);
  final microphone = linux == null ? null : PlatformMicrophone.forPlatform();
  final runtime = loadRuntime(
    home: otterHome,
    linux: linux,
    preferences: PlatformRuntimePreferences(),
    hostFolders: files == null ? null : () => files.folders,
    microphone: microphone,
    log: kDebugMode ? debugPrint : null,
  );
  final limit = linux != null && Platform.isAndroid
      ? androidProcessLimit()
      : null;
  final wayland = switch ((linux, runtime)) {
    (final linux?, final RuntimeViewModel runtime) => await _startWayland(
      linux,
      runtime,
      limit,
      microphone,
    ),
    _ => null,
  };
  final drives = WindowsDrives(() => files?.drives ?? const []);
  final windowsModel = windows == null ? null : _windows(windows, drives);
  final windowsRuntime = switch ((windows, windowsModel)) {
    (final windows?, final model?) => WindowsRuntimeInstall(
      WindowsFolders(windows.data),
      model.session,
    ),
    _ => null,
  };
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      volume: volume,
      screenshots: screenshots,
      files: files,
      notes: loadPlatformNotes(files),
      wallpaper: loadPlatformWallpaper(),
      runtime: runtime,
      processLimit: limit,
      microphone: microphone,
      monitor: displays.isSupported
          ? MonitorViewModel(displays, PlatformMonitorPreferences())
          : null,
      linuxApps: wayland?.apps,
      windowLibraries: wayland?.libraries,
      linuxNotifications: wayland?.notifications,
      linuxMedia: wayland?.media,
      linuxAppearance: wayland?.appearance,
      windowsApps: windowsModel == null
          ? null
          : WindowsApps(
              windowsModel.session,
              installed: () => windowsModel.installed,
              runtime: windowsRuntime,
              drives: drives,
              openPage: openPage,
            ),
      windows: windowsModel,
      androidApps: !kIsWeb && Platform.isAndroid
          ? AndroidApps(
              AndroidLink(),
              layouts: FileGameLayouts(),
              filesFor: AndroidGameFiles.new,
            )
          : null,
      backup: switch (PlatformBackup.forPlatform()) {
        final backend? => BackupChoice(backend),
        null => null,
      },
      updates: loadUpdates(),
      clipboard: PlatformClipboardHistory.forPlatform(),
    ),
  );
}

/// Windows, run by the engine in the APK once Settings → Windows installed
/// it. Only in the desktop's engine, as with Linux programs' windows.
WindowsViewModel _windows(WindowsSetup setup, WindowsDrives drives) {
  final folders = WindowsFolders(setup.data);
  return WindowsViewModel(
    WindowsDownloadInstaller(
      folders,
      unpacker: '${setup.libraries}/libpntsetup.so',
      sums: (asset) async =>
          Uint8List.sublistView(await rootBundle.load(asset)),
    ),
    WindowsSession(
      PocketNtEngine(
        folders,
        setup.libraries,
        guest: _guestProgram,
        drives: drives,
        log: kDebugMode,
      ),
      programs: WindowsPrograms(folders.programs),
    ),
    fit: setup.fit,
  );
}

/// One of the engine's own Windows programs, which the APK carries beside
/// Flutter's assets.
Future<Uint8List?> _guestProgram(String name) async {
  try {
    return Uint8List.sublistView(await rootBundle.load('windows/$name'));
  } on FlutterError {
    return null;
  }
}

/// The phone while the desktop is on a monitor: the touchpad, and behind it
/// a desktop of Otter's own apps. Android starts it in an engine of its own;
/// the one that runs `main`, and every program, went to the monitor.
@pragma('vm:entry-point')
Future<void> touchpadMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await DesktopStorage.open(
    PlatformPreferences(),
    layout: DesktopStorage.besideMonitorLayoutKey,
  );
  final files = await loadPlatformFiles();
  final linux = await locateLinux();
  _registerLicenses(linux: linux != null);
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      files: files,
      notes: loadPlatformNotes(files),
      wallpaper: loadPlatformWallpaper(),
      runtime: loadRuntime(
        home: otterHome,
        linux: linux,
        preferences: PlatformRuntimePreferences(),
        hostFolders: files == null ? null : () => files.folders,
      ),
      monitor: MonitorViewModel(
        DisplayService.forPlatform(),
        PlatformMonitorPreferences(),
      ),
      clipboard: PlatformClipboardHistory.forPlatform(),
    ),
  );
}

/// The Wayland socket Debian's programs connect to, at
/// `/run/user/0/wayland-0` inside Debian, their windows as Otter windows,
/// and the programs to start from the launcher. Only in the desktop's
/// engine, which takes them along to a monitor.
Future<
  ({
    LinuxApps apps,
    WindowLibraries libraries,
    LinuxNotifications notifications,
    LinuxMedia media,
    LinuxAppearance appearance,
  })?
>
_startWayland(
  LinuxSetup linux,
  RuntimeViewModel runtime,
  ProcessLimit? limit,
  PlatformMicrophone? microphone,
) async {
  final folders = LinuxFolders(linux.data);
  final root = folders.root;
  try {
    // Programs map the keymap, which Wayland wants ending in a zero byte.
    final layout = await rootBundle.load(
      'packages/otter_linux_apps/assets/keymaps/us.xkb',
    );
    final run = Directory(folders.run)..createSync(recursive: true);
    final keymap = File('${folders.linux}/keymap.xkb')
      ..writeAsBytesSync([...layout.buffer.asUint8List(), 0]);
    final host = await WaylandHost.start(
      '${run.path}/wayland-0',
      keymap: keymap,
      clipboard: const PlatformClipboard(),
      // Profile builds log too, for what pictures cost when compiled.
      log: kDebugMode || kProfileMode
          ? (message) => debugPrint('wayland: $message')
          : null,
    );
    // Debian's programs, started like a command in the Terminal. What they
    // print isn't kept.
    Future<int> start(String command) async {
      final run = runtime.debian.run(command, folder: '/root');
      unawaited(run.output.drain<void>());
      final code = await run.exitCode;
      limit?.ended(code);
      return code;
    }

    // One built on Chromium may refuse to run, which its window then says.
    Future<int> startProgram(String command) async {
      final run = runtime.debian.run(command, folder: '/root');
      final code = await LinuxChromium.exitOf(
        run.output.map((line) => line.text),
        run.exitCode,
      );
      limit?.ended(code);
      return code;
    }

    final programs = LinuxPrograms(root, start: startProgram)..watch();
    final libraries = WindowLibraries(debian: runtime.debian, root: root)
      ..check();
    // X programs' windows, once Settings → Linux installed Xwayland.
    final xwayland = XwaylandHost(
      root: root,
      start: start,
      compositor: host.compositor,
      log: host.compositor.log,
    )..check();
    libraries.addListener(xwayland.check);
    final apps = LinuxApps(host.compositor, programs: programs);
    // Their settings, their notifications and what they play, once one of
    // them brought the bus.
    final notifications = LinuxNotifications(log: host.compositor.log)
      ..activationToken = host.compositor.activationToken;
    final media = LinuxMedia(
      fileOf: runtime.debian.hostPathFor,
      appNamed: apps.appNamed,
      log: host.compositor.log,
    );
    final screenSaver = LinuxScreenSaver(log: host.compositor.log);
    screenSaver.held.addListener(
      () => host.compositor.asksAwake = screenSaver.held.value,
    );
    final appearance = LinuxAppearance(root: root, log: host.compositor.log);
    final bus = SessionBus(
      root: root,
      runtimeFolder: folders.run,
      onReady: (socket) {
        unawaited(notifications.connect(socket));
        unawaited(media.connect(socket));
        unawaited(screenSaver.connect(socket));
        unawaited(appearance.connect(socket));
      },
      onEnded: () {
        unawaited(media.disconnect());
        unawaited(screenSaver.disconnect());
        unawaited(appearance.disconnect());
      },
      start: start,
      log: host.compositor.log,
    )..check();
    programs.addListener(bus.check);
    libraries.addListener(bus.check);
    // Their links, in the device's browser.
    final links = LinuxLinks(
      root: root,
      runtimeFolder: folders.run,
      start: start,
      open: openPage,
      log: host.compositor.log,
    )..check();
    final vlc = LinuxVlc(root: root, start: start, log: host.compositor.log)
      ..check();
    programs.addListener(vlc.check);
    final chromium = LinuxChromium(root: root, log: host.compositor.log)
      ..check();
    programs.addListener(chromium.check);
    final titleBars = LinuxTitleBars(
      root: root,
      start: start,
      log: host.compositor.log,
    )..check();
    programs.addListener(titleBars.check);
    // Their sound, once it installed PulseAudio, and the microphone, once
    // Settings → Linux turned it on.
    final sound = switch (PlatformSound.forPlatform()) {
      final output? => SoundHost(
        root: root,
        runtimeFolder: folders.run,
        start: start,
        output: output,
        input: microphone,
        log: host.compositor.log,
      )..check(),
      null => null,
    };
    if (sound != null) libraries.addListener(sound.check);
    microphone?.onRefused = () => unawaited(runtime.setUseMicrophone(true));
    // Installing or removing Debian changes all of them.
    var installed = runtime.installed;
    // Draws their 3D pictures, once Settings → Linux turned it on.
    void checkGraphics() =>
        runtime.graphics?.setWanted(runtime.installed && runtime.useGraphics);
    checkGraphics();
    host.compositor
      ..sharpX = runtime.sharpX11
      ..pathFor = runtime.debian.pathFor;
    runtime.addListener(() {
      host.compositor.sharpX = runtime.sharpX11;
      sound?.microphone = runtime.useMicrophone;
      checkGraphics();
      if (runtime.installed == installed) return;
      installed = runtime.installed;
      programs.watch();
      libraries.check();
      xwayland.check();
      bus.check();
      links.check();
      appearance.check();
      sound?.check();
    });
    return (
      apps: apps,
      libraries: libraries,
      notifications: notifications,
      media: media,
      appearance: appearance,
    );
  } on SocketException catch (error) {
    debugPrint('wayland: no socket: ${error.osError?.message}');
    return null;
  }
}

/// Notices for what Otter bundles beyond its packages: the Inter font, the
/// keyboard layout from xkeyboard-config and, where they ship, PRoot with
/// the talloc library inside it, virglrenderer with libepoxy inside it,
/// PocketNT and the client of Shizuku.
void _registerLicenses({required bool linux, bool windows = false}) {
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'packages/fluffy_design/fonts/OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const ['Inter'], license);
    // The keyboard layout Linux programs get ships in every build.
    yield LicenseEntryWithLineBreaks(const [
      'xkeyboard-config',
    ], await rootBundle.loadString('assets/licenses/xkeyboard-config.txt'));
    for (final (package, asset) in [
      if (linux && !kIsWeb && Platform.isAndroid) ...const [
        ('virglrenderer', 'assets/licenses/virglrenderer.txt'),
        ('libepoxy', 'assets/licenses/libepoxy.txt'),
      ],
      if (linux) ...const [
        ('PRoot', 'assets/licenses/proot.txt'),
        ('talloc', 'assets/licenses/talloc.txt'),
      ],
      if (windows) ('PocketNT', 'assets/licenses/pocketnt.txt'),
      if (!kIsWeb && Platform.isAndroid)
        ('Shizuku-API', 'assets/licenses/shizuku-api.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        package,
      ], await rootBundle.loadString(asset));
    }
  });
}
