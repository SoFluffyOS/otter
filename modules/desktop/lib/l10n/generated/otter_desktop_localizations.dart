import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'otter_desktop_localizations_en.dart';
import 'otter_desktop_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of OtterDesktopLocalizations
/// returned by `OtterDesktopLocalizations.of(context)`.
///
/// Applications need to include `OtterDesktopLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/otter_desktop_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: OtterDesktopLocalizations.localizationsDelegates,
///   supportedLocales: OtterDesktopLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the OtterDesktopLocalizations.supportedLocales
/// property.
abstract class OtterDesktopLocalizations {
  OtterDesktopLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static OtterDesktopLocalizations of(BuildContext context) {
    return Localizations.of<OtterDesktopLocalizations>(
      context,
      OtterDesktopLocalizations,
    )!;
  }

  static const LocalizationsDelegate<OtterDesktopLocalizations> delegate =
      _OtterDesktopLocalizationsDelegate();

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

  /// An app's name, in the dock and the launcher
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get appFiles;

  /// An app's name, in the dock and the launcher
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get appNotes;

  /// An app's name, in the dock and the launcher
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get appSettings;

  /// An app's name, in the dock and the launcher
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get appTerminal;

  /// Tooltip of the Otter button in the system tray
  ///
  /// In en, this message translates to:
  /// **'About Otter'**
  String get trayAbout;

  /// Tooltip of the Otter button in the system tray when Otter can't save
  ///
  /// In en, this message translates to:
  /// **'Settings apply to this session only'**
  String get trayTemporary;

  /// Tooltip of the Otter button in the system tray after a save failed
  ///
  /// In en, this message translates to:
  /// **'Some changes could not be saved'**
  String get trayWriteFailed;

  /// For screen readers: the Otter button in the system tray when saving has a problem
  ///
  /// In en, this message translates to:
  /// **'Otter. {status}'**
  String trayStatusLabel(String status);

  /// Button in About Otter that lists the licenses
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get aboutLicenses;

  /// Button in About Otter that opens Settings
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get aboutSettings;

  /// Button that closes About Otter
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get aboutDone;

  /// Line under the name in About Otter
  ///
  /// In en, this message translates to:
  /// **'Local desktop preview'**
  String get aboutTagline;

  /// No description provided for @aboutIntro.
  ///
  /// In en, this message translates to:
  /// **'Browse your files, run programs, and write notes that are saved as you type.'**
  String get aboutIntro;

  /// No description provided for @aboutIntroMemory.
  ///
  /// In en, this message translates to:
  /// **'Browse offline samples in Files. Edit a copy in Notes or start a new draft with the plus button. Closing a note or exiting Otter clears the text.'**
  String get aboutIntroMemory;

  /// No description provided for @aboutStorageReady.
  ///
  /// In en, this message translates to:
  /// **'Otter doesn\'t send your notes, settings or window layouts anywhere by itself. No account is needed.'**
  String get aboutStorageReady;

  /// No description provided for @aboutStorageTemporary.
  ///
  /// In en, this message translates to:
  /// **'Device storage is unavailable. Settings and layouts will last for this session only.'**
  String get aboutStorageTemporary;

  /// No description provided for @aboutStorageWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Some changes could not be saved.'**
  String get aboutStorageWriteFailed;

  /// Button that tries to save the changes again
  ///
  /// In en, this message translates to:
  /// **'Retry saving'**
  String get aboutRetrySaving;

  /// Licenses at the end names the button that lists them
  ///
  /// In en, this message translates to:
  /// **'Otter is free software under the GNU General Public License, version 3. Parts it includes keep their own licenses, listed under Licenses.'**
  String get aboutLicense;

  /// Title of the dialog listing the licenses of the parts Otter includes
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get licensesTitle;

  /// Button that closes the licenses dialog
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get licensesClose;

  /// Hint in the search field of the licenses dialog
  ///
  /// In en, this message translates to:
  /// **'Search packages'**
  String get licensesSearch;

  /// No description provided for @licensesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load licenses'**
  String get licensesLoadFailed;

  /// For screen readers, while the licenses load
  ///
  /// In en, this message translates to:
  /// **'Loading licenses'**
  String get licensesLoading;

  /// No description provided for @licensesNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching packages'**
  String get licensesNoMatch;

  /// Tooltip of the button in Notes with a menu of the last notes
  ///
  /// In en, this message translates to:
  /// **'Open a note'**
  String get notesOpen;

  /// In the menu of the last notes, when there is none
  ///
  /// In en, this message translates to:
  /// **'No other notes'**
  String get notesNoOther;

  /// At the bottom of a note, which is written to a file while one types
  ///
  /// In en, this message translates to:
  /// **'Saved as you type'**
  String get notesSaved;

  /// No description provided for @notesSavedHint.
  ///
  /// In en, this message translates to:
  /// **'Each note is a text file in the folder {folder} in Files.'**
  String notesSavedHint(String folder);

  /// Where a text file that isn't a note is open in Notes
  ///
  /// In en, this message translates to:
  /// **'What you type goes into this file. Undo takes it back.'**
  String get notesSavedFileHint;

  /// No description provided for @notesNotText.
  ///
  /// In en, this message translates to:
  /// **'Notes can\'t open this file: it\'s larger than 500 KB, or not plain text.'**
  String get notesNotText;

  /// At the bottom of a note that couldn't be written
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get notesNotSaved;

  /// No description provided for @notesNotSavedHint.
  ///
  /// In en, this message translates to:
  /// **'Otter can\'t write this note. Check that there is free space.'**
  String get notesNotSavedHint;

  /// No description provided for @notesNotSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'This note isn\'t saved'**
  String get notesNotSavedTitle;

  /// No description provided for @notesNotSavedBody.
  ///
  /// In en, this message translates to:
  /// **'Otter can\'t write it. Check that there is free space, or copy the text elsewhere. Closing the window again discards the changes.'**
  String get notesNotSavedBody;

  /// The first note on a wide screen, which the person can edit. The first line is its title
  ///
  /// In en, this message translates to:
  /// **'Welcome to Otter\n\nWrite a note here, or open a text file in Files to edit it. Open a second note with the plus button.\n\nMove a window by its title. Drag to an edge to place it beside another window.\n\nNotes are saved as you type, and are text files in Files.'**
  String get notesWelcome;

  /// The same where notes aren't saved, as in a browser. Edit a copy is a button in Files
  ///
  /// In en, this message translates to:
  /// **'Welcome to Otter\n\nWrite a note here, or choose Edit a copy in Files to start from a text file. Open a second note with the plus button.\n\nMove a window by its title. Drag to an edge to place it beside another window.\n\nDrafts stay in memory until you close the window or exit Otter.'**
  String get notesWelcomeMemory;

  /// No description provided for @screenshotSaved.
  ///
  /// In en, this message translates to:
  /// **'Screenshot saved'**
  String get screenshotSaved;

  /// No description provided for @screenshotSavedBody.
  ///
  /// In en, this message translates to:
  /// **'It is in Pictures, in the folder Screenshots.'**
  String get screenshotSavedBody;

  /// No description provided for @screenshotFailed.
  ///
  /// In en, this message translates to:
  /// **'The screenshot couldn\'t be saved'**
  String get screenshotFailed;

  /// No description provided for @screenshotFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Check that there is free space on the phone.'**
  String get screenshotFailedBody;

  /// Title of a notification
  ///
  /// In en, this message translates to:
  /// **'Settings last until you close Otter'**
  String get storageTemporaryTitle;

  /// Text of a notification
  ///
  /// In en, this message translates to:
  /// **'Otter couldn\'t open its saved setup, so changes stay in this session.'**
  String get storageTemporaryBody;

  /// Title of a notification
  ///
  /// In en, this message translates to:
  /// **'Some changes weren\'t saved'**
  String get storageWriteFailedTitle;

  /// Text of a notification
  ///
  /// In en, this message translates to:
  /// **'Otter keeps them for now and tries again with your next change.'**
  String get storageWriteFailedBody;

  /// Button on a notification that saves the changes again
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get storageTryAgain;

  /// Name of the place in Files that holds the sample documents Otter comes with
  ///
  /// In en, this message translates to:
  /// **'Samples'**
  String get filesSamples;

  /// Name in Files of the phone's shared storage
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get filesThisPhone;

  /// In the menu Open with: Android's sheet to choose an app for the file
  ///
  /// In en, this message translates to:
  /// **'Android app…'**
  String get filesAndroidApp;

  /// No description provided for @filesNoAndroidApp.
  ///
  /// In en, this message translates to:
  /// **'No app on your phone opens this file'**
  String get filesNoAndroidApp;

  /// No description provided for @filesCantShare.
  ///
  /// In en, this message translates to:
  /// **'Android couldn\'t share these files'**
  String get filesCantShare;

  /// In the menu Open with: whatever the computer opens such files with
  ///
  /// In en, this message translates to:
  /// **'The system\'s program'**
  String get filesSystemProgram;

  /// No description provided for @filesNoSystemProgram.
  ///
  /// In en, this message translates to:
  /// **'No program on this computer opens this file'**
  String get filesNoSystemProgram;

  /// Name in Files of the person's home folder on a computer
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get filesHome;

  /// Name of a kind of notification in Android's settings, a noun: the progress of installing Debian or Windows, and of long copies in Files
  ///
  /// In en, this message translates to:
  /// **'Installs and file work'**
  String get installsChannel;

  /// Name of a page in Settings, a noun
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupPage;

  /// A switch in Settings, a verb
  ///
  /// In en, this message translates to:
  /// **'Back up notes and settings'**
  String get backupNotes;

  /// More words that find the backup switch in Settings, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'google account cloud copy restore new phone transfer reinstall'**
  String get backupKeywords;

  /// Explains the switch that backs up notes and settings, below it
  ///
  /// In en, this message translates to:
  /// **'Android then copies them to your Google Account, or straight to a new phone, as long as Android\'s own backup is on. Debian, Windows and your other files stay out. Turning this off doesn\'t delete a copy already made.'**
  String get backupDetail;

  /// Name of a kind of notification in Android's settings, a noun: programs that go on while the person is in another app
  ///
  /// In en, this message translates to:
  /// **'Running programs'**
  String get runningChannel;

  /// A notification while commands or programs run and the person is in another app
  ///
  /// In en, this message translates to:
  /// **'Your programs keep running'**
  String get runningTitle;

  /// No description provided for @runningBody.
  ///
  /// In en, this message translates to:
  /// **'Open Otter to get back to them.'**
  String get runningBody;

  /// Button in that notification, a verb: the phone stays awake with its screen off, so that the programs go on
  ///
  /// In en, this message translates to:
  /// **'Keep awake'**
  String get runningStayAwake;

  /// No description provided for @runningAwakeBody.
  ///
  /// In en, this message translates to:
  /// **'They go on with the screen off too, which uses more battery.'**
  String get runningAwakeBody;

  /// Button in that notification, a verb: the phone may sleep again
  ///
  /// In en, this message translates to:
  /// **'Let it sleep'**
  String get runningSleep;
}

class _OtterDesktopLocalizationsDelegate
    extends LocalizationsDelegate<OtterDesktopLocalizations> {
  const _OtterDesktopLocalizationsDelegate();

  @override
  Future<OtterDesktopLocalizations> load(Locale locale) {
    return SynchronousFuture<OtterDesktopLocalizations>(
      lookupOtterDesktopLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_OtterDesktopLocalizationsDelegate old) => false;
}

OtterDesktopLocalizations lookupOtterDesktopLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return OtterDesktopLocalizationsEn();
    case 'vi':
      return OtterDesktopLocalizationsVi();
  }

  throw FlutterError(
    'OtterDesktopLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
