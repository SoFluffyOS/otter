// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'linux_apps_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LinuxAppsLocalizationsEn extends LinuxAppsLocalizations {
  LinuxAppsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String windowNotClosing(String name) {
    return '$name hasn\'t closed. Close it again to force it to quit.';
  }

  @override
  String get windowKeyboard => 'On-screen keyboard';

  @override
  String programStarting(String name) {
    return 'Starting $name…';
  }

  @override
  String programEnded(String name) {
    return '$name ended without opening a window.';
  }

  @override
  String programRefused(String name) {
    return '$name doesn\'t run as root with its sandbox on, and everything in Debian here is root. To open it anyway, see Settings → Linux → Chromium without its sandbox.';
  }

  @override
  String get filesNotShared =>
      'Debian doesn\'t have this folder. Turn it on in Settings → Linux.';
}
