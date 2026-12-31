import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'updates_localizations_en.dart';
import 'updates_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of UpdatesLocalizations
/// returned by `UpdatesLocalizations.of(context)`.
///
/// Applications need to include `UpdatesLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/updates_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: UpdatesLocalizations.localizationsDelegates,
///   supportedLocales: UpdatesLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the UpdatesLocalizations.supportedLocales
/// property.
abstract class UpdatesLocalizations {
  UpdatesLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static UpdatesLocalizations of(BuildContext context) {
    return Localizations.of<UpdatesLocalizations>(
      context,
      UpdatesLocalizations,
    )!;
  }

  static const LocalizationsDelegate<UpdatesLocalizations> delegate =
      _UpdatesLocalizationsDelegate();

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

  /// The page in Settings about new versions of Otter
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updatesPage;

  /// Title above the version of Otter that runs, and whether a newer one is out
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get updatesVersion;

  /// Words that find the setting in search
  ///
  /// In en, this message translates to:
  /// **'version update upgrade new release install download check github changelog'**
  String get updatesVersionKeywords;

  /// No description provided for @updatesHave.
  ///
  /// In en, this message translates to:
  /// **'You have Otter {version}.'**
  String updatesHave(String version);

  /// No description provided for @updatesChecking.
  ///
  /// In en, this message translates to:
  /// **'Asking GitHub for the newest version…'**
  String get updatesChecking;

  /// No description provided for @updatesLatest.
  ///
  /// In en, this message translates to:
  /// **'Otter {version} is the newest version.'**
  String updatesLatest(String version);

  /// No description provided for @updatesOut.
  ///
  /// In en, this message translates to:
  /// **'Otter {release} is out. You have {version}. Installing it closes Otter and everything open in it. Your notes, files and settings stay.'**
  String updatesOut(String release, String version);

  /// No description provided for @updatesOutByHand.
  ///
  /// In en, this message translates to:
  /// **'Otter {release} is out. You have {version}.'**
  String updatesOutByHand(String release, String version);

  /// No description provided for @updatesDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading Otter {release}. You can go on working meanwhile.'**
  String updatesDownloading(String release);

  /// No description provided for @updatesVerifying.
  ///
  /// In en, this message translates to:
  /// **'Checking the download'**
  String get updatesVerifying;

  /// No description provided for @updatesConfirming.
  ///
  /// In en, this message translates to:
  /// **'Android asks whether to install Otter {release}. Otter closes for it: open it again if it doesn\'t come back by itself. The first time, Android also wants you to allow Otter to install apps.'**
  String updatesConfirming(String release);

  /// Button that asks for the newest version
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get updatesCheckNow;

  /// Button that downloads and installs the new version
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get updatesInstall;

  /// Button that stops the download
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get updatesStop;

  /// Button that shows Android's install prompt again
  ///
  /// In en, this message translates to:
  /// **'Ask again'**
  String get updatesAskAgain;

  /// No description provided for @updatesTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get updatesTryAgain;

  /// Button that opens the web page to download the new version from
  ///
  /// In en, this message translates to:
  /// **'Download page'**
  String get updatesDownloadPage;

  /// No description provided for @updatesWhatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new in Otter {release}'**
  String updatesWhatsNew(String release);

  /// No description provided for @updatesNoNotes.
  ///
  /// In en, this message translates to:
  /// **'This version came without notes.'**
  String get updatesNoNotes;

  /// Setting: whether Otter asks for new versions by itself
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updatesChecks;

  /// No description provided for @updatesChecksDetail.
  ///
  /// In en, this message translates to:
  /// **'Once a day, Otter asks GitHub for its newest version. GitHub sees your internet address, as any website does, and nothing else about you. Nothing is installed unless you say so.'**
  String get updatesChecksDetail;

  /// No description provided for @updatesNoticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Otter {release} is out'**
  String updatesNoticeTitle(String release);

  /// No description provided for @updatesNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'See what\'s new, and get it, in Settings → Updates.'**
  String get updatesNoticeBody;

  /// No description provided for @updatesProblemCheck.
  ///
  /// In en, this message translates to:
  /// **'GitHub couldn\'t be reached. Check the connection and try again.'**
  String get updatesProblemCheck;

  /// No description provided for @updatesProblemDownload.
  ///
  /// In en, this message translates to:
  /// **'The download didn\'t finish. Check the connection and try again: Otter goes on where it stopped.'**
  String get updatesProblemDownload;

  /// No description provided for @updatesProblemSpace.
  ///
  /// In en, this message translates to:
  /// **'There isn\'t enough free space for the update.'**
  String get updatesProblemSpace;

  /// No description provided for @updatesProblemChecksum.
  ///
  /// In en, this message translates to:
  /// **'The download doesn\'t match the checksum on GitHub, so Otter deleted it. Nothing was installed.'**
  String get updatesProblemChecksum;

  /// No description provided for @updatesProblemMissing.
  ///
  /// In en, this message translates to:
  /// **'This version has no file for this device yet. Try again later.'**
  String get updatesProblemMissing;

  /// No description provided for @updatesProblemInstall.
  ///
  /// In en, this message translates to:
  /// **'Android didn\'t install the update. Try again, or get it from the download page.'**
  String get updatesProblemInstall;
}

class _UpdatesLocalizationsDelegate
    extends LocalizationsDelegate<UpdatesLocalizations> {
  const _UpdatesLocalizationsDelegate();

  @override
  Future<UpdatesLocalizations> load(Locale locale) {
    return SynchronousFuture<UpdatesLocalizations>(
      lookupUpdatesLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_UpdatesLocalizationsDelegate old) => false;
}

UpdatesLocalizations lookupUpdatesLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return UpdatesLocalizationsEn();
    case 'vi':
      return UpdatesLocalizationsVi();
  }

  throw FlutterError(
    'UpdatesLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
