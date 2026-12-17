import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';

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
  runApp(
    OtterApp(
      storage: storage,
      battery: PlatformBattery.forPlatform(),
      files: files,
    ),
  );
}
