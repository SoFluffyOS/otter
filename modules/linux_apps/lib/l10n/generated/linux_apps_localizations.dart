import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'linux_apps_localizations_en.dart';
import 'linux_apps_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of LinuxAppsLocalizations
/// returned by `LinuxAppsLocalizations.of(context)`.
///
/// Applications need to include `LinuxAppsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/linux_apps_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: LinuxAppsLocalizations.localizationsDelegates,
///   supportedLocales: LinuxAppsLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the LinuxAppsLocalizations.supportedLocales
/// property.
abstract class LinuxAppsLocalizations {
  LinuxAppsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static LinuxAppsLocalizations of(BuildContext context) {
    return Localizations.of<LinuxAppsLocalizations>(
      context,
      LinuxAppsLocalizations,
    )!;
  }

  static const LocalizationsDelegate<LinuxAppsLocalizations> delegate =
      _LinuxAppsLocalizationsDelegate();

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

  /// Shown in a Linux program's window a moment after the person closed it, when the program hasn't closed
  ///
  /// In en, this message translates to:
  /// **'{name} hasn\'t closed. Close it again to force it to quit.'**
  String windowNotClosing(String name);

  /// A switch in the title bar of a Linux program's window that shows or hides the phone's keyboard, for programs that can't say when they want text
  ///
  /// In en, this message translates to:
  /// **'On-screen keyboard'**
  String get windowKeyboard;

  /// Shown in the window of a Linux program started from the launcher, until the program opens its window
  ///
  /// In en, this message translates to:
  /// **'Starting {name}…'**
  String programStarting(String name);

  /// Shown in the window of a Linux program started from the launcher, when the program ended before opening a window
  ///
  /// In en, this message translates to:
  /// **'{name} ended without opening a window.'**
  String programEnded(String name);

  /// Shown in the window of a Linux program started from the launcher, when it is built on Chromium and refused to start. The setting's name is the one in Settings → Linux
  ///
  /// In en, this message translates to:
  /// **'{name} doesn\'t run as root with its sandbox on, and everything in Debian here is root. To open it anyway, see Settings → Linux → Chromium without its sandbox.'**
  String programRefused(String name);

  /// Shown over a Linux program while files are dragged over it that are in none of the folders of the device that Debian can see
  ///
  /// In en, this message translates to:
  /// **'Debian doesn\'t have this folder. Turn it on in Settings → Linux.'**
  String get filesNotShared;
}

class _LinuxAppsLocalizationsDelegate
    extends LocalizationsDelegate<LinuxAppsLocalizations> {
  const _LinuxAppsLocalizationsDelegate();

  @override
  Future<LinuxAppsLocalizations> load(Locale locale) {
    return SynchronousFuture<LinuxAppsLocalizations>(
      lookupLinuxAppsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_LinuxAppsLocalizationsDelegate old) => false;
}

LinuxAppsLocalizations lookupLinuxAppsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return LinuxAppsLocalizationsEn();
    case 'vi':
      return LinuxAppsLocalizationsVi();
  }

  throw FlutterError(
    'LinuxAppsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
