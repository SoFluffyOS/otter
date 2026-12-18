import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_monitor/otter_monitor.dart';
import 'package:otter_runtime/otter_runtime.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await BrowserContextMenu.disableContextMenu();
  }

  final storage = await DesktopStorage.open(PlatformPreferences());
  final files = await loadPlatformFiles();
  final displays = DisplayService.forPlatform();
  final linux = await locateLinux();
  _registerLicenses(linux: linux != null);
  final runtime = loadRuntime(
    home: otterHome,
    linux: linux,
    preferences: PlatformRuntimePreferences(),
  );
  final wayland = switch ((linux, runtime)) {
    (final linux?, final RuntimeViewModel runtime) => await _startWayland(
      linux,
      runtime,
    ),
    _ => null,
  };
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      files: files,
      wallpaper: loadPlatformWallpaper(),
      runtime: runtime,
      monitor: displays.isSupported
          ? MonitorViewModel(displays, PlatformMonitorPreferences())
          : null,
      linuxApps: wayland?.$1,
      windowLibraries: wayland?.$2,
    ),
  );
}

/// The second desktop, on a monitor attached to the phone. Android starts
/// it in an engine of its own; the phone's engine keeps running `main`.
@pragma('vm:entry-point')
Future<void> monitorMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await DesktopStorage.open(
    PlatformPreferences(),
    layout: DesktopStorage.monitorLayoutKey,
  );
  final files = await loadPlatformFiles();
  final linux = await locateLinux();
  _registerLicenses(linux: linux != null);
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      files: files,
      wallpaper: loadPlatformWallpaper(),
      runtime: loadRuntime(
        home: otterHome,
        linux: linux,
        preferences: PlatformRuntimePreferences(),
      ),
      monitorLink: MonitorLink(DisplayService.forPlatform()),
    ),
  );
}

/// The Wayland socket Debian's programs connect to, at
/// `/run/user/0/wayland-0` inside Debian, their windows as Otter windows,
/// and the programs to start from the launcher. Only in the phone's
/// engine: the monitor's desktop shows no Linux windows.
Future<(LinuxApps, WindowLibraries)?> _startWayland(
  LinuxSetup linux,
  RuntimeViewModel runtime,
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
      // Profile builds log too, for what pictures cost when compiled.
      log: kDebugMode || kProfileMode
          ? (message) => debugPrint('wayland: $message')
          : null,
    );
    // Debian's programs, started like a command in the Terminal. What they
    // print isn't kept.
    Future<int> start(String command) {
      final run = runtime.debian.run(command, folder: '/root');
      unawaited(run.output.drain<void>());
      return run.exitCode;
    }

    final programs = LinuxPrograms(root, start: start)..watch();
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
    // Installing or removing Debian changes all three.
    var installed = runtime.installed;
    runtime.addListener(() {
      if (runtime.installed == installed) return;
      installed = runtime.installed;
      programs.watch();
      libraries.check();
      xwayland.check();
    });
    return (LinuxApps(host.compositor, programs: programs), libraries);
  } on SocketException catch (error) {
    debugPrint('wayland: no socket: ${error.osError?.message}');
    return null;
  }
}

/// Notices for what Otter bundles beyond its packages: the Inter font, the
/// keyboard layout from xkeyboard-config and, where it ships, PRoot with
/// the talloc library inside it.
void _registerLicenses({required bool linux}) {
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'packages/fluffy_design/fonts/OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const ['Inter'], license);
    // The keyboard layout Linux programs get ships in every build.
    yield LicenseEntryWithLineBreaks(const [
      'xkeyboard-config',
    ], await rootBundle.loadString('assets/licenses/xkeyboard-config.txt'));
    if (!linux) return;
    for (final (package, asset) in const [
      ('PRoot', 'assets/licenses/proot.txt'),
      ('talloc', 'assets/licenses/talloc.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        package,
      ], await rootBundle.loadString(asset));
    }
  });
}
