import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_monitor/otter_monitor.dart';
import 'package:otter_runtime/otter_runtime.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'packages/fluffy_design/fonts/OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(const ['Inter'], license);
  });
  if (kIsWeb) {
    await BrowserContextMenu.disableContextMenu();
  }

  final storage = await DesktopStorage.open(PlatformPreferences());
  final files = await loadPlatformFiles();
  final displays = DisplayService.forPlatform();
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      files: files,
      wallpaper: loadPlatformWallpaper(),
      runtime: loadRuntime(home: otterHome),
      monitor: displays.isSupported
          ? MonitorViewModel(displays, PlatformMonitorPreferences())
          : null,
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
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      files: files,
      wallpaper: loadPlatformWallpaper(),
      runtime: loadRuntime(home: otterHome),
      monitorLink: MonitorLink(DisplayService.forPlatform()),
    ),
  );
}
