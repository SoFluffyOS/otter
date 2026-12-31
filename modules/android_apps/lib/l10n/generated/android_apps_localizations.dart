import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'android_apps_localizations_en.dart';
import 'android_apps_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AndroidAppsLocalizations
/// returned by `AndroidAppsLocalizations.of(context)`.
///
/// Applications need to include `AndroidAppsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/android_apps_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AndroidAppsLocalizations.localizationsDelegates,
///   supportedLocales: AndroidAppsLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AndroidAppsLocalizations.supportedLocales
/// property.
abstract class AndroidAppsLocalizations {
  AndroidAppsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AndroidAppsLocalizations of(BuildContext context) {
    return Localizations.of<AndroidAppsLocalizations>(
      context,
      AndroidAppsLocalizations,
    )!;
  }

  static const LocalizationsDelegate<AndroidAppsLocalizations> delegate =
      _AndroidAppsLocalizationsDelegate();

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

  /// The page in Settings about showing the phone's apps in Otter windows
  ///
  /// In en, this message translates to:
  /// **'Android apps'**
  String get androidPage;

  /// Setting: whether the phone's apps show in Otter windows
  ///
  /// In en, this message translates to:
  /// **'Apps in windows'**
  String get androidWindows;

  /// Words that find the setting in search
  ///
  /// In en, this message translates to:
  /// **'android apps phone windows adb helper shizuku'**
  String get androidWindowsKeywords;

  /// No description provided for @androidOn.
  ///
  /// In en, this message translates to:
  /// **'On. The phone\'s apps are in the launcher, and each opens in a window of its own.'**
  String get androidOn;

  /// No description provided for @androidOff.
  ///
  /// In en, this message translates to:
  /// **'Off. The phone\'s apps open on its own screen. Android only lets a helper show them in windows. To start it without a computer, install the app Shizuku and follow its steps: Otter finds it by itself. Or turn on USB debugging, connect the phone to a computer and run this command there. The helper ends when Otter closes, or when the phone restarts.'**
  String get androidOff;

  /// No description provided for @androidStopped.
  ///
  /// In en, this message translates to:
  /// **'Off. The phone\'s apps open on its own screen. Start Shizuku, and Otter shows them in windows. Shizuku has to be started again each time the phone restarts.'**
  String get androidStopped;

  /// No description provided for @androidAsk.
  ///
  /// In en, this message translates to:
  /// **'Off. The phone\'s apps open on its own screen. Shizuku can start the helper that shows them in windows, from now on each time you open Otter.'**
  String get androidAsk;

  /// No description provided for @androidRefused.
  ///
  /// In en, this message translates to:
  /// **'Off. The phone\'s apps open on its own screen. Shizuku could start the helper that shows them in windows, but isn\'t allowed to for Otter. Turn on Otter in Shizuku\'s list of apps.'**
  String get androidRefused;

  /// No description provided for @androidReady.
  ///
  /// In en, this message translates to:
  /// **'Off. The phone\'s apps open on its own screen. The helper that shows them in windows isn\'t running.'**
  String get androidReady;

  /// Button that opens the app Shizuku
  ///
  /// In en, this message translates to:
  /// **'Open Shizuku'**
  String get androidOpenShizuku;

  /// Button that has the app Shizuku start the helper
  ///
  /// In en, this message translates to:
  /// **'Use Shizuku'**
  String get androidUseShizuku;

  /// No description provided for @androidStart.
  ///
  /// In en, this message translates to:
  /// **'Start the helper'**
  String get androidStart;

  /// No description provided for @androidUnsupported.
  ///
  /// In en, this message translates to:
  /// **'The phone\'s apps open on its own screen. Showing them in windows needs Android 13 or later.'**
  String get androidUnsupported;

  /// Button that copies the command to run on the computer
  ///
  /// In en, this message translates to:
  /// **'Copy the command for a computer'**
  String get androidCopy;

  /// Shown in an app's window until the app shows
  ///
  /// In en, this message translates to:
  /// **'Opening {name}…'**
  String androidStarting(String name);

  /// No description provided for @androidNotOpened.
  ///
  /// In en, this message translates to:
  /// **'{name} didn\'t open.'**
  String androidNotOpened(String name);

  /// No description provided for @androidHelperGone.
  ///
  /// In en, this message translates to:
  /// **'The helper for Android apps ended. Start it again from Settings → Android apps.'**
  String get androidHelperGone;

  /// Button in an Android app's title bar: goes one step back in the app, as Android's back gesture does
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get androidBack;

  /// In an Android app's window menu: opens the app full screen on the phone and closes its window
  ///
  /// In en, this message translates to:
  /// **'Move to the phone\'s screen'**
  String get androidToPhone;
}

class _AndroidAppsLocalizationsDelegate
    extends LocalizationsDelegate<AndroidAppsLocalizations> {
  const _AndroidAppsLocalizationsDelegate();

  @override
  Future<AndroidAppsLocalizations> load(Locale locale) {
    return SynchronousFuture<AndroidAppsLocalizations>(
      lookupAndroidAppsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AndroidAppsLocalizationsDelegate old) => false;
}

AndroidAppsLocalizations lookupAndroidAppsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AndroidAppsLocalizationsEn();
    case 'vi':
      return AndroidAppsLocalizationsVi();
  }

  throw FlutterError(
    'AndroidAppsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
