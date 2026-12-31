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
  String get androidWindowsKeywords =>
      'android apps phone windows adb helper shizuku';

  @override
  String get androidOn =>
      'On. The phone\'s apps are in the launcher, and each opens in a window of its own.';

  @override
  String get androidOff =>
      'Off. The phone\'s apps open on its own screen. Android only lets a helper show them in windows. To start it without a computer, install the app Shizuku and follow its steps: Otter finds it by itself. Or turn on USB debugging, connect the phone to a computer and run this command there. The helper ends when Otter closes, or when the phone restarts.';

  @override
  String get androidStopped =>
      'Off. The phone\'s apps open on its own screen. Start Shizuku, and Otter shows them in windows. Shizuku has to be started again each time the phone restarts.';

  @override
  String get androidAsk =>
      'Off. The phone\'s apps open on its own screen. Shizuku can start the helper that shows them in windows, from now on each time you open Otter.';

  @override
  String get androidRefused =>
      'Off. The phone\'s apps open on its own screen. Shizuku could start the helper that shows them in windows, but isn\'t allowed to for Otter. Turn on Otter in Shizuku\'s list of apps.';

  @override
  String get androidReady =>
      'Off. The phone\'s apps open on its own screen. The helper that shows them in windows isn\'t running.';

  @override
  String get androidOpenShizuku => 'Open Shizuku';

  @override
  String get androidUseShizuku => 'Use Shizuku';

  @override
  String get androidStart => 'Start the helper';

  @override
  String get androidUnsupported =>
      'The phone\'s apps open on its own screen. Showing them in windows needs Android 13 or later.';

  @override
  String get androidCopy => 'Copy the command for a computer';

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
