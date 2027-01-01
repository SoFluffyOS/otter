import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'windows_apps_localizations_en.dart';
import 'windows_apps_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of WindowsAppsLocalizations
/// returned by `WindowsAppsLocalizations.of(context)`.
///
/// Applications need to include `WindowsAppsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/windows_apps_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: WindowsAppsLocalizations.localizationsDelegates,
///   supportedLocales: WindowsAppsLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the WindowsAppsLocalizations.supportedLocales
/// property.
abstract class WindowsAppsLocalizations {
  WindowsAppsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static WindowsAppsLocalizations of(BuildContext context) {
    return Localizations.of<WindowsAppsLocalizations>(
      context,
      WindowsAppsLocalizations,
    )!;
  }

  static const LocalizationsDelegate<WindowsAppsLocalizations> delegate =
      _WindowsAppsLocalizationsDelegate();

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

  /// Windows' file manager, as Windows itself names it
  ///
  /// In en, this message translates to:
  /// **'File Explorer'**
  String get windowsExplorer;

  /// Windows' text editor, as Windows itself names it
  ///
  /// In en, this message translates to:
  /// **'Notepad'**
  String get windowsNotepad;

  /// Windows' command line, as Windows itself names it
  ///
  /// In en, this message translates to:
  /// **'Command Prompt'**
  String get windowsCommandPrompt;

  /// Shown in a program's window while Windows starts
  ///
  /// In en, this message translates to:
  /// **'Starting Windows…'**
  String get windowsStarting;

  /// Shown in the window of a Windows program until the program opens its own
  ///
  /// In en, this message translates to:
  /// **'Starting {name}…'**
  String windowsProgramStarting(String name);

  /// Shown a while after starting a Windows program that opened no window
  ///
  /// In en, this message translates to:
  /// **'{name} hasn\'t opened a window. It may still do so, or it can\'t run here.'**
  String windowsNoWindow(String name);

  /// Shown in the window that waits for a file opened in Windows, when none of Windows' programs opens it
  ///
  /// In en, this message translates to:
  /// **'Windows has no program for {name}. Install one, or open the file with an app on your phone.'**
  String windowsNoProgram(String name);

  /// Shown in Files when a file can't be opened in Windows because of its name
  ///
  /// In en, this message translates to:
  /// **'Windows can\'t open a file with a name like this. Characters such as : and ? aren\'t allowed there, nor is a dot or a space at the end. Rename it first.'**
  String get windowsBadName;

  /// Shown in a program's window when Windows ended by itself
  ///
  /// In en, this message translates to:
  /// **'Windows stopped. Close this window and start the program again.'**
  String get windowsLost;

  /// Shown in a program's window when it can't start
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t start: Windows has no {file}. It may come with the program, or with something the program needs first.'**
  String windowsMissing(String name, String file);

  /// Shown in a program's window when it can't start, above a button that installs the runtime
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t start: Windows has no {file}. It\'s part of Microsoft\'s Visual C++ runtime, which many programs need. Otter can download it from Microsoft ({size}) and install it. By going on you accept Microsoft\'s license for it.'**
  String windowsMissingRuntime(String name, String file, String size);

  /// A button that installs Microsoft's Visual C++ runtime
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get windowsRuntimeInstall;

  /// An install step
  ///
  /// In en, this message translates to:
  /// **'Downloading the Visual C++ runtime'**
  String get windowsRuntimeDownloading;

  /// An install step
  ///
  /// In en, this message translates to:
  /// **'Installing the Visual C++ runtime. This can take a minute.'**
  String get windowsRuntimeInstalling;

  /// Shown in place of the message that a program can't start
  ///
  /// In en, this message translates to:
  /// **'The Visual C++ runtime is installed. Start {name} again.'**
  String windowsRepaired(String name);

  /// The installer's error number follows on the next line
  ///
  /// In en, this message translates to:
  /// **'Microsoft\'s installer couldn\'t install the runtime.'**
  String get windowsProblemRuntime;

  /// A size in megabytes
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String windowsMegabytes(String size);

  /// A switch in the window menu that shows or hides the phone's keyboard
  ///
  /// In en, this message translates to:
  /// **'On-screen keyboard'**
  String get windowsKeyboard;

  /// A setting's title: running programs made for Windows
  ///
  /// In en, this message translates to:
  /// **'Windows programs'**
  String get windowsPrograms;

  /// Words that find the setting in search
  ///
  /// In en, this message translates to:
  /// **'windows exe program app microsoft install remove download size storage pocketnt'**
  String get windowsProgramsKeywords;

  /// Before installing
  ///
  /// In en, this message translates to:
  /// **'Run Windows programs, each in an Otter window. Otter downloads Windows 11 in English from Microsoft: {download}. Installing needs {needed} of free space, and Windows takes about {installed} afterwards. By going on you accept Microsoft\'s terms for using Windows: {terms}'**
  String windowsIntro(
    String download,
    String needed,
    String installed,
    String terms,
  );

  /// A button
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get windowsInstall;

  /// After an install was stopped
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} is downloaded. Going on starts from there.'**
  String windowsPaused(String done, String total);

  /// A button that goes on with a stopped download
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get windowsGoOn;

  /// A button that deletes what was downloaded so far
  ///
  /// In en, this message translates to:
  /// **'Delete download'**
  String get windowsDiscard;

  /// An install step
  ///
  /// In en, this message translates to:
  /// **'Downloading Windows. You can use other apps meanwhile.'**
  String get windowsDownloading;

  /// An install step: comparing the file with its checksum
  ///
  /// In en, this message translates to:
  /// **'Checking the download'**
  String get windowsChecking;

  /// An install step
  ///
  /// In en, this message translates to:
  /// **'Unpacking Windows. You can use other apps meanwhile.'**
  String get windowsUnpacking;

  /// Title of the notification with the progress, while the person is in another app
  ///
  /// In en, this message translates to:
  /// **'Installing Windows'**
  String get windowsNotice;

  /// How far an install step is
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String windowsAmount(String done, String total);

  /// A button that stops an install. The download so far stays
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get windowsPause;

  /// When Windows is installed
  ///
  /// In en, this message translates to:
  /// **'Windows 11, build {build}, installed on {date}. Its programs are in the launcher.'**
  String windowsInstalled(String build, String date);

  /// When Windows runs
  ///
  /// In en, this message translates to:
  /// **'Windows is running. It stops by itself a while after its last window closes.'**
  String get windowsRunning;

  /// A button that ends Windows and every program in it at once
  ///
  /// In en, this message translates to:
  /// **'Stop Windows'**
  String get windowsStop;

  /// A button
  ///
  /// In en, this message translates to:
  /// **'Remove Windows'**
  String get windowsRemove;

  /// While Windows is deleted
  ///
  /// In en, this message translates to:
  /// **'Removing Windows…'**
  String get windowsRemoving;

  /// A dialog's title
  ///
  /// In en, this message translates to:
  /// **'Remove Windows?'**
  String get windowsRemoveTitle;

  /// A dialog's text
  ///
  /// In en, this message translates to:
  /// **'Everything in Windows is deleted, including the programs you installed and the files in its folders. Windows programs that are open end without saving.'**
  String get windowsRemoveBody;

  /// A button that deletes Windows
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get windowsRemoveConfirm;

  /// A button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get windowsCancel;

  /// A button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get windowsTryAgain;

  /// A button that puts an error message away
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get windowsDismiss;

  /// Shown in place of the install button
  ///
  /// In en, this message translates to:
  /// **'This device can\'t run Windows programs. They need memory pages of 4 KB, and this device\'s are larger.'**
  String get windowsUnfit;

  /// A setting's title
  ///
  /// In en, this message translates to:
  /// **'About Windows in Otter'**
  String get windowsAbout;

  /// Words that find the setting in search
  ///
  /// In en, this message translates to:
  /// **'license gpl source pocketnt microsoft terms privacy'**
  String get windowsAboutKeywords;

  /// About text
  ///
  /// In en, this message translates to:
  /// **'Windows comes unchanged from {host}, Microsoft\'s own server, and is checked before it\'s used. Microsoft\'s terms apply to it: {terms}. Otter isn\'t made or endorsed by Microsoft. An engine based on PocketNT, free software under the GNU GPL, version 3, runs the programs without a virtual machine. It isn\'t a security boundary: a Windows program can read Otter\'s own files and use the network. Only run programs you trust.'**
  String windowsAboutBody(String host, String terms);

  /// An error
  ///
  /// In en, this message translates to:
  /// **'Microsoft\'s server couldn\'t be reached. Check the connection and try again.'**
  String get windowsProblemUnreachable;

  /// An error
  ///
  /// In en, this message translates to:
  /// **'Microsoft\'s server stopped answering. Check the connection and try again.'**
  String get windowsProblemTimeout;

  /// The server's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Microsoft\'s server answered with an error.'**
  String get windowsProblemServer;

  /// An error
  ///
  /// In en, this message translates to:
  /// **'Not enough free space. Installing needs {needed}, and {free} is free.'**
  String windowsProblemSpace(String needed, String free);

  /// An error
  ///
  /// In en, this message translates to:
  /// **'The download isn\'t the file Microsoft made, so Otter deleted it.'**
  String get windowsProblemChecksum;

  /// The unpacker's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Windows couldn\'t be unpacked.'**
  String get windowsProblemUnpack;

  /// The system's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Windows couldn\'t be removed.'**
  String get windowsProblemRemove;

  /// The system's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get windowsProblemUnexpected;

  /// A size in gigabytes
  ///
  /// In en, this message translates to:
  /// **'{size} GB'**
  String windowsGigabytes(String size);
}

class _WindowsAppsLocalizationsDelegate
    extends LocalizationsDelegate<WindowsAppsLocalizations> {
  const _WindowsAppsLocalizationsDelegate();

  @override
  Future<WindowsAppsLocalizations> load(Locale locale) {
    return SynchronousFuture<WindowsAppsLocalizations>(
      lookupWindowsAppsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_WindowsAppsLocalizationsDelegate old) => false;
}

WindowsAppsLocalizations lookupWindowsAppsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return WindowsAppsLocalizationsEn();
    case 'vi':
      return WindowsAppsLocalizationsVi();
  }

  throw FlutterError(
    'WindowsAppsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
