// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'android_apps_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AndroidAppsLocalizationsEn extends AndroidAppsLocalizations {
  AndroidAppsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get androidPage => 'Android apps';

  @override
  String get androidWindows => 'Apps in windows';

  @override
  String get androidWindowsKeywords => 'android apps phone windows adb helper';

  @override
  String get androidOn =>
      'On. The phone\'s apps are in the launcher, and each opens in a window of its own.';

  @override
  String get androidOff =>
      'Off. Android only lets a helper started from a computer do this. Turn on USB debugging, connect the phone and run this command there. The helper ends when Otter closes, or when the phone restarts.';

  @override
  String get androidUnsupported => 'This needs Android 13 or later.';

  @override
  String get androidCopy => 'Copy the command';

  @override
  String androidStarting(String name) {
    return 'Opening $name…';
  }

  @override
  String androidNotOpened(String name) {
    return '$name didn\'t open.';
  }

  @override
  String get androidHelperGone =>
      'The helper for Android apps ended. Start it again from Settings → Android apps.';

  @override
  String get androidBack => 'Back';

  @override
  String get androidToPhone => 'Move to the phone\'s screen';
}
