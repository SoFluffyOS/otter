// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'monitor_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class MonitorLocalizationsEn extends MonitorLocalizations {
  MonitorLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get monitorSection => 'Monitor';

  @override
  String get monitorAutoOpen => 'Open on an attached monitor';

  @override
  String get monitorAutoOpenKeywords =>
      'automatically display screen hdmi usb-c external';

  @override
  String get monitorOwnWallpaper => 'Different wallpaper on the monitor';

  @override
  String get monitorOwnWallpaperKeywords =>
      'background picture photo separate own external display';

  @override
  String get monitorNotAllowed =>
      'This phone doesn\'t let Otter show on the monitor';

  @override
  String monitorGone(String name) {
    return '$name isn\'t connected anymore';
  }

  @override
  String get monitorGoneUnnamed => 'The monitor isn\'t connected anymore';

  @override
  String get monitorUnpluggedDetail => 'Its windows are on this phone now.';

  @override
  String get monitorOk => 'OK';

  @override
  String get monitorLookAtPhone => 'Look at your phone';

  @override
  String get monitorLookAtPhoneDetail =>
      'Come back to the touchpad when you\'re done.';

  @override
  String monitorShowingOn(String name) {
    return 'Otter is on $name';
  }

  @override
  String get monitorShowingUnnamed => 'Otter is on the monitor';

  @override
  String get monitorTouchpad => 'Touchpad';

  @override
  String monitorAttached(String name) {
    return '$name is attached';
  }

  @override
  String get monitorOpenThere => 'Open there';

  @override
  String monitorMirrors(String name) {
    return '$name mirrors this phone';
  }

  @override
  String get monitorMirrorsDetail => 'This phone doesn\'t let apps open there.';

  @override
  String get touchpadPhoneIsTouchpad => 'Your phone is its touchpad';

  @override
  String get touchpadUsePhone => 'Use the phone';

  @override
  String touchpadStopShowing(String name) {
    return 'Stop showing on $name';
  }

  @override
  String get touchpadStopShowingUnnamed => 'Stop showing on the monitor';

  @override
  String touchpadFor(String name) {
    return 'Touchpad for $name';
  }

  @override
  String get touchpadForUnnamed => 'Touchpad for the monitor';

  @override
  String get touchpadHintTap =>
      'Slide to move the pointer, tap to click, two fingers to scroll, hold to right-click';

  @override
  String get touchpadHintButtons =>
      'Slide to move the pointer, two fingers to scroll, hold to right-click';

  @override
  String get touchpadGuideTap =>
      'Slide to move · Tap to click\nTwo fingers to scroll · Hold to right-click';

  @override
  String get touchpadGuideButtons =>
      'Slide to move · Click with the buttons\nTwo fingers to scroll · Hold to right-click';

  @override
  String get touchpadSearchApps => 'Search apps';

  @override
  String get touchpadNextWindow => 'Next window';

  @override
  String get touchpadKeyboard => 'Keyboard';

  @override
  String get touchpadHideKeyboard => 'Hide keyboard';

  @override
  String get touchpadNotifications => 'Notifications';

  @override
  String get touchpadClick => 'Click';

  @override
  String get touchpadRightClick => 'Right-click';

  @override
  String get touchpadSpeed => 'Touchpad speed';

  @override
  String get touchpadSpeedKeywords => 'pointer cursor mouse sensitivity';

  @override
  String get touchpadSpeedSlowest => 'Slowest';

  @override
  String get touchpadSpeedSlow => 'Slow';

  @override
  String get touchpadSpeedNormal => 'Normal';

  @override
  String get touchpadSpeedFast => 'Fast';

  @override
  String get touchpadSpeedFastest => 'Fastest';

  @override
  String get touchpadNaturalScroll => 'Natural scrolling';

  @override
  String get touchpadNaturalScrollKeywords =>
      'touchpad two fingers reverse direction content';

  @override
  String get touchpadTapToClick => 'Tap to click';

  @override
  String get touchpadTapToClickKeywords => 'touchpad tap buttons click';

  @override
  String get touchpadDarken => 'Darken the phone while you don\'t touch it';

  @override
  String get touchpadDarkenKeywords =>
      'touchpad screen off black dim battery burn-in oled';

  @override
  String get touchpadKeyLeft => 'Left';

  @override
  String get touchpadKeyUp => 'Up';

  @override
  String get touchpadKeyDown => 'Down';

  @override
  String get touchpadKeyRight => 'Right';

  @override
  String get touchpadKeyBackspace => 'Backspace';

  @override
  String get touchpadKeyEnter => 'Enter';

  @override
  String get touchpadKeySelectAll => 'Select all';

  @override
  String get touchpadKeyCopy => 'Copy';

  @override
  String get touchpadKeyPaste => 'Paste';

  @override
  String get touchpadKeyUndo => 'Undo';
}
