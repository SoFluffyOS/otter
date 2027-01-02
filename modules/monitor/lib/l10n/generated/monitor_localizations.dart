import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'monitor_localizations_en.dart';
import 'monitor_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of MonitorLocalizations
/// returned by `MonitorLocalizations.of(context)`.
///
/// Applications need to include `MonitorLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/monitor_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: MonitorLocalizations.localizationsDelegates,
///   supportedLocales: MonitorLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the MonitorLocalizations.supportedLocales
/// property.
abstract class MonitorLocalizations {
  MonitorLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static MonitorLocalizations of(BuildContext context) {
    return Localizations.of<MonitorLocalizations>(
      context,
      MonitorLocalizations,
    )!;
  }

  static const LocalizationsDelegate<MonitorLocalizations> delegate =
      _MonitorLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// A page in Settings: Otter on a monitor attached to the phone
  ///
  /// In en, this message translates to:
  /// **'Monitor'**
  String get monitorSection;

  /// Setting: Otter opens on a monitor as soon as one is plugged in
  ///
  /// In en, this message translates to:
  /// **'Open on an attached monitor'**
  String get monitorAutoOpen;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'automatically display screen hdmi usb-c external'**
  String get monitorAutoOpenKeywords;

  /// Setting: a wallpaper chosen while Otter is on the monitor is the monitor's only, and the phone keeps its own
  ///
  /// In en, this message translates to:
  /// **'Different wallpaper on the monitor'**
  String get monitorOwnWallpaper;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'background picture photo separate own external display'**
  String get monitorOwnWallpaperKeywords;

  /// No description provided for @monitorNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'This phone doesn\'t let Otter show on the monitor'**
  String get monitorNotAllowed;

  /// No description provided for @monitorGone.
  ///
  /// In en, this message translates to:
  /// **'{name} isn\'t connected anymore'**
  String monitorGone(String name);

  /// No description provided for @monitorGoneUnnamed.
  ///
  /// In en, this message translates to:
  /// **'The monitor isn\'t connected anymore'**
  String get monitorGoneUnnamed;

  /// No description provided for @monitorUnpluggedDetail.
  ///
  /// In en, this message translates to:
  /// **'Its windows are on this phone now.'**
  String get monitorUnpluggedDetail;

  /// Button that puts away a notice about the monitor
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get monitorOk;

  /// Notice on the monitor: a page of Android's, such as a permission's, or another app opened on the phone's own screen
  ///
  /// In en, this message translates to:
  /// **'Look at your phone'**
  String get monitorLookAtPhone;

  /// No description provided for @monitorLookAtPhoneDetail.
  ///
  /// In en, this message translates to:
  /// **'Come back to the touchpad when you\'re done.'**
  String get monitorLookAtPhoneDetail;

  /// No description provided for @monitorShowingOn.
  ///
  /// In en, this message translates to:
  /// **'Otter is on {name}'**
  String monitorShowingOn(String name);

  /// No description provided for @monitorShowingUnnamed.
  ///
  /// In en, this message translates to:
  /// **'Otter is on the monitor'**
  String get monitorShowingUnnamed;

  /// Button that turns the phone back into the monitor's touchpad
  ///
  /// In en, this message translates to:
  /// **'Touchpad'**
  String get monitorTouchpad;

  /// No description provided for @monitorAttached.
  ///
  /// In en, this message translates to:
  /// **'{name} is attached'**
  String monitorAttached(String name);

  /// Button that shows Otter on the attached monitor
  ///
  /// In en, this message translates to:
  /// **'Open there'**
  String get monitorOpenThere;

  /// The monitor shows a copy of the phone's screen
  ///
  /// In en, this message translates to:
  /// **'{name} mirrors this phone'**
  String monitorMirrors(String name);

  /// No description provided for @monitorMirrorsDetail.
  ///
  /// In en, this message translates to:
  /// **'This phone doesn\'t let apps open there.'**
  String get monitorMirrorsDetail;

  /// Under: Otter is on HDMI screen
  ///
  /// In en, this message translates to:
  /// **'Your phone is its touchpad'**
  String get touchpadPhoneIsTouchpad;

  /// Button that shows the phone's own desktop instead of the touchpad
  ///
  /// In en, this message translates to:
  /// **'Use the phone'**
  String get touchpadUsePhone;

  /// Button that closes Otter on the monitor
  ///
  /// In en, this message translates to:
  /// **'Stop showing on {name}'**
  String touchpadStopShowing(String name);

  /// Button that closes Otter on the monitor
  ///
  /// In en, this message translates to:
  /// **'Stop showing on the monitor'**
  String get touchpadStopShowingUnnamed;

  /// For screen readers: the touchpad area
  ///
  /// In en, this message translates to:
  /// **'Touchpad for {name}'**
  String touchpadFor(String name);

  /// For screen readers: the touchpad area
  ///
  /// In en, this message translates to:
  /// **'Touchpad for the monitor'**
  String get touchpadForUnnamed;

  /// For screen readers: how the touchpad works
  ///
  /// In en, this message translates to:
  /// **'Slide to move the pointer, tap to click, two fingers to scroll, hold to right-click'**
  String get touchpadHintTap;

  /// For screen readers: how the touchpad works when a tap doesn't click
  ///
  /// In en, this message translates to:
  /// **'Slide to move the pointer, two fingers to scroll, hold to right-click'**
  String get touchpadHintButtons;

  /// On the touchpad until it is first touched. Two lines
  ///
  /// In en, this message translates to:
  /// **'Slide to move · Tap to click\nTwo fingers to scroll · Hold to right-click'**
  String get touchpadGuideTap;

  /// On the touchpad until it is first touched, when a tap doesn't click. Two lines
  ///
  /// In en, this message translates to:
  /// **'Slide to move · Click with the buttons\nTwo fingers to scroll · Hold to right-click'**
  String get touchpadGuideButtons;

  /// Button that opens the launcher on the monitor
  ///
  /// In en, this message translates to:
  /// **'Search apps'**
  String get touchpadSearchApps;

  /// Button that brings the next window forward on the monitor
  ///
  /// In en, this message translates to:
  /// **'Next window'**
  String get touchpadNextWindow;

  /// Button that shows the phone's keyboard to type on the monitor
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get touchpadKeyboard;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Hide keyboard'**
  String get touchpadHideKeyboard;

  /// Button that opens the notifications on the monitor
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get touchpadNotifications;

  /// The left button under the touchpad. A verb
  ///
  /// In en, this message translates to:
  /// **'Click'**
  String get touchpadClick;

  /// The right button under the touchpad. A verb
  ///
  /// In en, this message translates to:
  /// **'Right-click'**
  String get touchpadRightClick;

  /// Setting: how far the pointer goes for a finger's move
  ///
  /// In en, this message translates to:
  /// **'Touchpad speed'**
  String get touchpadSpeed;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'pointer cursor mouse sensitivity'**
  String get touchpadSpeedKeywords;

  /// A choice of touchpad speed
  ///
  /// In en, this message translates to:
  /// **'Slowest'**
  String get touchpadSpeedSlowest;

  /// A choice of touchpad speed
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get touchpadSpeedSlow;

  /// A choice of touchpad speed
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get touchpadSpeedNormal;

  /// A choice of touchpad speed
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get touchpadSpeedFast;

  /// A choice of touchpad speed
  ///
  /// In en, this message translates to:
  /// **'Fastest'**
  String get touchpadSpeedFastest;

  /// Setting: content follows the fingers, as on a phone
  ///
  /// In en, this message translates to:
  /// **'Natural scrolling'**
  String get touchpadNaturalScroll;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'touchpad two fingers reverse direction content'**
  String get touchpadNaturalScrollKeywords;

  /// Setting: a tap on the touchpad clicks
  ///
  /// In en, this message translates to:
  /// **'Tap to click'**
  String get touchpadTapToClick;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'touchpad tap buttons click'**
  String get touchpadTapToClickKeywords;

  /// Setting: after a minute without a touch, the phone's screen goes black. It still works as the touchpad
  ///
  /// In en, this message translates to:
  /// **'Darken the phone while you don\'t touch it'**
  String get touchpadDarken;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'touchpad screen off black dim battery burn-in oled'**
  String get touchpadDarkenKeywords;

  /// The left arrow key
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get touchpadKeyLeft;

  /// The up arrow key
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get touchpadKeyUp;

  /// The down arrow key
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get touchpadKeyDown;

  /// The right arrow key
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get touchpadKeyRight;

  /// The key that deletes the character before the cursor
  ///
  /// In en, this message translates to:
  /// **'Backspace'**
  String get touchpadKeyBackspace;

  /// The Enter key
  ///
  /// In en, this message translates to:
  /// **'Enter'**
  String get touchpadKeyEnter;

  /// A key that selects all the text in the field on the monitor
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get touchpadKeySelectAll;

  /// A key that copies the selected text on the monitor. A verb
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get touchpadKeyCopy;

  /// A key that pastes on the monitor. A verb
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get touchpadKeyPaste;

  /// A key that undoes the last change on the monitor. A verb
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get touchpadKeyUndo;
}

class _MonitorLocalizationsDelegate
    extends LocalizationsDelegate<MonitorLocalizations> {
  const _MonitorLocalizationsDelegate();

  @override
  Future<MonitorLocalizations> load(Locale locale) {
    return SynchronousFuture<MonitorLocalizations>(
      lookupMonitorLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_MonitorLocalizationsDelegate old) => false;
}

MonitorLocalizations lookupMonitorLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return MonitorLocalizationsEn();
    case 'vi':
      return MonitorLocalizationsVi();
  }

  throw FlutterError(
    'MonitorLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
