import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'runtime_localizations_en.dart';
import 'runtime_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of RuntimeLocalizations
/// returned by `RuntimeLocalizations.of(context)`.
///
/// Applications need to include `RuntimeLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/runtime_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: RuntimeLocalizations.localizationsDelegates,
///   supportedLocales: RuntimeLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the RuntimeLocalizations.supportedLocales
/// property.
abstract class RuntimeLocalizations {
  RuntimeLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static RuntimeLocalizations of(BuildContext context) {
    return Localizations.of<RuntimeLocalizations>(
      context,
      RuntimeLocalizations,
    )!;
  }

  static const LocalizationsDelegate<RuntimeLocalizations> delegate =
      _RuntimeLocalizationsDelegate();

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

  /// What runs the Terminal's commands on Android without Debian. A choice under Terminal uses
  ///
  /// In en, this message translates to:
  /// **'Android\'s own tools'**
  String get terminalNativeAndroid;

  /// What runs the Terminal's commands on Windows
  ///
  /// In en, this message translates to:
  /// **'Windows\' command prompt'**
  String get terminalNativeWindows;

  /// What runs the Terminal's commands on Linux and macOS
  ///
  /// In en, this message translates to:
  /// **'this computer\'s shell'**
  String get terminalNativeOther;

  /// What runs the Terminal's commands where nothing can, as in a browser
  ///
  /// In en, this message translates to:
  /// **'nothing'**
  String get terminalNoRuntime;

  /// No description provided for @terminalUnavailableBrowser.
  ///
  /// In en, this message translates to:
  /// **'The terminal needs Otter on a phone or computer. A browser can\'t run commands.'**
  String get terminalUnavailableBrowser;

  /// No description provided for @terminalDebianMissing.
  ///
  /// In en, this message translates to:
  /// **'Debian isn\'t installed.'**
  String get terminalDebianMissing;

  /// A key in the row under the Terminal on a phone, read aloud by a screen reader
  ///
  /// In en, this message translates to:
  /// **'Left arrow'**
  String get terminalKeyLeft;

  /// A key in the row under the Terminal on a phone, read aloud by a screen reader
  ///
  /// In en, this message translates to:
  /// **'Up arrow'**
  String get terminalKeyUp;

  /// A key in the row under the Terminal on a phone, read aloud by a screen reader
  ///
  /// In en, this message translates to:
  /// **'Down arrow'**
  String get terminalKeyDown;

  /// A key in the row under the Terminal on a phone, read aloud by a screen reader
  ///
  /// In en, this message translates to:
  /// **'Right arrow'**
  String get terminalKeyRight;

  /// A switch in the row of keys under the Terminal on a phone, read aloud by a screen reader: the on-screen keyboard may put letters together, as Vietnamese Telex does, and sends each word when it's finished
  ///
  /// In en, this message translates to:
  /// **'Type whole words'**
  String get terminalWholeWords;

  /// Names the menu a right-click opens in the Terminal, for a screen reader
  ///
  /// In en, this message translates to:
  /// **'Terminal menu'**
  String get terminalMenu;

  /// Copies the selected text in the Terminal. A verb
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get terminalCopy;

  /// Types the clipboard's text into the Terminal. A verb
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get terminalPaste;

  /// Selects all the text in the Terminal
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get terminalSelectAll;

  /// Under the Terminal after its shell ended, as after the command exit
  ///
  /// In en, this message translates to:
  /// **'The shell ended.'**
  String get terminalEnded;

  /// Under the Terminal after its shell ended with an error code
  ///
  /// In en, this message translates to:
  /// **'The shell ended with code {code}.'**
  String terminalExitCode(String code);

  /// Under the Terminal when no shell could be started
  ///
  /// In en, this message translates to:
  /// **'The shell couldn\'t start: {reason}'**
  String terminalFailed(String reason);

  /// Button that starts a new shell after the last one ended
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get terminalRestart;

  /// Words, separated by spaces, that find the Debian setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'linux debian proot apt packages install remove download size storage'**
  String get linuxDebianKeywords;

  /// Setting: what a new Terminal runs commands with, Debian or the device's own tools
  ///
  /// In en, this message translates to:
  /// **'Terminal uses'**
  String get linuxTerminalUses;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'runtime shell device tools toybox debian'**
  String get linuxTerminalUsesKeywords;

  /// No description provided for @linuxAbout.
  ///
  /// In en, this message translates to:
  /// **'About Debian in Otter'**
  String get linuxAbout;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'license gpl source proot dns name servers privacy'**
  String get linuxAboutKeywords;

  /// No description provided for @linuxAboutBody.
  ///
  /// In en, this message translates to:
  /// **'Packages come unchanged from {source}, and each keeps its own license, listed in /usr/share/doc inside Debian. Otter runs them with PRoot, which is free software under the GNU GPL, version 2. PRoot is not a security boundary: a program that sets out to can reach whatever Otter can. The device\'s folders show inside only where you turn them on. Debian looks up names through {nameservers}; edit /etc/resolv.conf inside Debian to change that. A Terminal opened after you change these settings uses the new choice.'**
  String linuxAboutBody(String source, String nameservers);

  /// No description provided for @linuxIntro.
  ///
  /// In en, this message translates to:
  /// **'Run Linux programs and install more with apt in the Terminal. Otter downloads Debian 13 from Debian\'s own servers and runs it without root access. Nothing is downloaded until you continue.'**
  String get linuxIntro;

  /// Button that reads how much installing Debian downloads, before installing
  ///
  /// In en, this message translates to:
  /// **'Check download size'**
  String get linuxCheckSize;

  /// No description provided for @linuxReadingList.
  ///
  /// In en, this message translates to:
  /// **'Reading Debian\'s package list…'**
  String get linuxReadingList;

  /// Button that stops reading the package list or installing
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get linuxCancel;

  /// What installing Debian takes, before installing
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 package: {download} to download, about {installed} on this device.} other{{count} packages: {download} to download, about {installed} on this device.}}'**
  String linuxPlan(int count, String download, String installed);

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Install Debian'**
  String get linuxInstall;

  /// No description provided for @linuxInstalled.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{release} for {architecture}, installed {date} with 1 package. Use apt in the Terminal to add more.} other{{release} for {architecture}, installed {date} with {count} packages. Use apt in the Terminal to add more.}}'**
  String linuxInstalled(
    int count,
    String release,
    String architecture,
    String date,
  );

  /// Button. A verb
  ///
  /// In en, this message translates to:
  /// **'Remove Debian'**
  String get linuxRemove;

  /// No description provided for @linuxRemoving.
  ///
  /// In en, this message translates to:
  /// **'Removing Debian…'**
  String get linuxRemoving;

  /// Button after removing Debian failed
  ///
  /// In en, this message translates to:
  /// **'Try removing again'**
  String get linuxTryRemovingAgain;

  /// Button after installing Debian failed
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get linuxTryAgain;

  /// Button that puts away the problem after installing failed
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get linuxDismiss;

  /// A step of installing Debian. Fills {step} in linuxStepPercent
  ///
  /// In en, this message translates to:
  /// **'Reading the package list'**
  String get linuxStepPackageList;

  /// A step of installing Debian. Fills {step} in linuxStepPercent
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get linuxStepDownload;

  /// A step of installing Debian. Fills {step} in linuxStepPercent
  ///
  /// In en, this message translates to:
  /// **'Unpacking'**
  String get linuxStepUnpack;

  /// A step of installing Debian. Fills {step} in linuxStepPercent
  ///
  /// In en, this message translates to:
  /// **'Setting up'**
  String get linuxStepConfigure;

  /// A step of installing Debian. Fills {step} in linuxStepPercent
  ///
  /// In en, this message translates to:
  /// **'Finishing'**
  String get linuxStepFinish;

  /// Above the progress bar while installing Debian
  ///
  /// In en, this message translates to:
  /// **'{step}, {percent} %'**
  String linuxStepPercent(String step, String percent);

  /// Under the progress bar as installing Debian begins
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get linuxActivityStarting;

  /// Under the progress bar while installing Debian
  ///
  /// In en, this message translates to:
  /// **'Downloading from {mirror}'**
  String linuxActivityDownloadingFrom(String mirror);

  /// Under the progress bar while installing Debian
  ///
  /// In en, this message translates to:
  /// **'Downloading {package}'**
  String linuxActivityDownloading(String package);

  /// Under the progress bar while installing Debian
  ///
  /// In en, this message translates to:
  /// **'Unpacking {package}'**
  String linuxActivityUnpacking(String package);

  /// Under the progress bar while installing Debian
  ///
  /// In en, this message translates to:
  /// **'Setting up {package}'**
  String linuxActivitySettingUp(String package);

  /// Under the progress bar as installing Debian ends
  ///
  /// In en, this message translates to:
  /// **'Finishing'**
  String get linuxActivityFinishing;

  /// No description provided for @linuxRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Debian?'**
  String get linuxRemoveTitle;

  /// Button that removes Debian. A verb
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get linuxRemoveConfirm;

  /// No description provided for @linuxRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Everything inside Debian is deleted, including programs you added and files in its folders. Terminals that use it stop working.'**
  String get linuxRemoveBody;

  /// A size in megabytes
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String linuxMegabytes(String size);

  /// No description provided for @linuxProblemUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Debian\'s servers couldn\'t be reached. Check the connection and try again.'**
  String get linuxProblemUnreachable;

  /// No description provided for @linuxProblemTimeout.
  ///
  /// In en, this message translates to:
  /// **'Debian\'s servers stopped answering. Check the connection and try again.'**
  String get linuxProblemTimeout;

  /// The server's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Debian\'s servers answered with an error.'**
  String get linuxProblemServerError;

  /// A mirror is a server that holds a copy of Debian
  ///
  /// In en, this message translates to:
  /// **'This mirror has no Debian packages for {architecture}.'**
  String linuxProblemNoPackages(String architecture);

  /// Settings → Linux, when the device lacks room to install Debian
  ///
  /// In en, this message translates to:
  /// **'There isn\'t enough free space. Debian needs about {size}, and {free} is free.'**
  String linuxProblemSpace(String size, String free);

  /// Settings → Linux, when the signature on Debian's InRelease file doesn't check out
  ///
  /// In en, this message translates to:
  /// **'Debian\'s list of packages isn\'t signed with Debian\'s key, so Otter didn\'t use it.'**
  String get linuxProblemSignature;

  /// No description provided for @linuxProblemChecksum.
  ///
  /// In en, this message translates to:
  /// **'A file from Debian didn\'t match its checksum: {file}'**
  String linuxProblemChecksum(String file);

  /// The system's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t unpack {package}.'**
  String linuxProblemUnpack(String package);

  /// The last lines Debian printed follow
  ///
  /// In en, this message translates to:
  /// **'Setting up Debian failed (exit code {code}).'**
  String linuxProblemSetup(String code);

  /// No description provided for @linuxProblemMissingPackage.
  ///
  /// In en, this message translates to:
  /// **'Debian has no package for {names}.'**
  String linuxProblemMissingPackage(String names);

  /// The system's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Debian couldn\'t be removed.'**
  String get linuxProblemRemove;

  /// The system's own words follow on the next line
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get linuxProblemUnexpected;

  /// Settings → Linux: which folders of the phone or computer show inside Debian, a switch for each
  ///
  /// In en, this message translates to:
  /// **'This device\'s folders in Debian'**
  String get linuxShared;

  /// Words, separated by spaces, that find the setting in Settings' search. Not shown
  ///
  /// In en, this message translates to:
  /// **'share files storage downloads documents pictures sdcard mount'**
  String get linuxSharedKeywords;

  /// No description provided for @linuxSharedBody.
  ///
  /// In en, this message translates to:
  /// **'The folders you turn on show in {folder}. Programs in Debian can then read, change and delete what is in them, and browsers save to Downloads when it\'s on. Terminals and programs that are open already don\'t notice.'**
  String linuxSharedBody(String folder);

  /// No description provided for @linuxSharedNoAccess.
  ///
  /// In en, this message translates to:
  /// **'The phone\'s own folders show here once Otter has access to them.'**
  String get linuxSharedNoAccess;

  /// Button that opens Android's page for access to all files
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get linuxSharedAllow;

  /// Settings → Linux: the item about Linux programs that open windows, such as a text editor
  ///
  /// In en, this message translates to:
  /// **'Programs with windows'**
  String get linuxWindows;

  /// Search words for the Programs with windows setting, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'apps gui gtk wayland x11 xwayland sound audio pulseaudio libraries launcher'**
  String get linuxWindowsKeywords;

  /// Settings → Linux, before the libraries for programs with windows are installed
  ///
  /// In en, this message translates to:
  /// **'Linux programs with windows open as Otter windows, and the ones you install show in the launcher. Most need GTK, icons and a font, older ones the X server Xwayland, and all of them PulseAudio for sound. Otter installs them with apt from Debian\'s servers.'**
  String get linuxWindowsMissing;

  /// Button: installs the libraries Linux programs with windows need
  ///
  /// In en, this message translates to:
  /// **'Install libraries'**
  String get linuxWindowsInstall;

  /// Settings → Linux, while the libraries for programs with windows install
  ///
  /// In en, this message translates to:
  /// **'Installing libraries…'**
  String get linuxWindowsInstalling;

  /// Settings → Linux, once the libraries for programs with windows are installed. mousepad is a Linux program's name
  ///
  /// In en, this message translates to:
  /// **'Libraries installed. Programs you install with apt in the Terminal, such as mousepad, show in the launcher.'**
  String get linuxWindowsInstalled;

  /// Settings → Linux, when installing the libraries failed; apt's last lines follow
  ///
  /// In en, this message translates to:
  /// **'The libraries weren\'t installed. apt said:'**
  String get linuxWindowsFailed;

  /// Settings → Linux: a switch. X11 is the older way Linux programs show windows
  ///
  /// In en, this message translates to:
  /// **'Sharp X11 programs'**
  String get linuxSharp;

  /// Search words for the Sharp X11 programs setting, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'blurry text scale dpi pixels small xwayland x11 old'**
  String get linuxSharpKeywords;

  /// Settings → Linux, under the switch Sharp X11 programs
  ///
  /// In en, this message translates to:
  /// **'Programs made for X11 look a little blurry on a sharp screen. Turn this on and their text is sharp, but icons can get smaller, and a program that can\'t scale itself looks small all over. Close and open the ones that are open already.'**
  String get linuxSharpBody;

  /// Settings → Linux: a switch. Linux programs then draw 3D pictures on the device's graphics chip (GPU), not on its processor
  ///
  /// In en, this message translates to:
  /// **'3D on the graphics chip'**
  String get linuxGraphics;

  /// Search words for the setting 3D on the graphics chip, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'gpu opengl mesa virgl games fast fps speed acceleration webgl'**
  String get linuxGraphicsKeywords;

  /// Settings → Linux, under the switch 3D on the graphics chip
  ///
  /// In en, this message translates to:
  /// **'Games and other programs with rich 3D pictures can run several times faster. Simple ones can get a little slower. This is new: if a program looks wrong or closes by itself, turn it off again. It counts for programs and Terminals you open from now on.'**
  String get linuxGraphicsBody;

  /// Settings → Linux, under the switch 3D on the graphics chip, when it is on and doesn't work
  ///
  /// In en, this message translates to:
  /// **'Otter couldn\'t use this device\'s graphics chip, so Linux programs draw without it.'**
  String get linuxGraphicsFailed;

  /// Settings → Linux: a switch. Linux programs can then record with the device's microphone
  ///
  /// In en, this message translates to:
  /// **'Microphone for Linux programs'**
  String get linuxMicrophone;

  /// Search words for the setting Microphone for Linux programs, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'mic microphone record recording audio input voice call dictation permission'**
  String get linuxMicrophoneKeywords;

  /// Settings → Linux, under the switch Microphone for Linux programs
  ///
  /// In en, this message translates to:
  /// **'For calls, dictation and recording. Android asks you first. Every program in Debian can then listen, without asking you again, so turn it on only if you trust what you installed. Otter opens the microphone only while a program records, and shows a notification then.'**
  String get linuxMicrophoneBody;

  /// Settings → Linux, under the switch Microphone for Linux programs, after the person or Android refused. Permissions and Microphone are Android's own names, as its settings show them in this language
  ///
  /// In en, this message translates to:
  /// **'Android doesn\'t let Otter use the microphone. To allow it, open Otter\'s page in Android\'s settings, choose Permissions, then Microphone, and turn this on again.'**
  String get linuxMicrophoneRefused;

  /// A button that opens Otter's page in Android's settings
  ///
  /// In en, this message translates to:
  /// **'Open Android\'s settings'**
  String get linuxMicrophoneOpen;

  /// Title of a notification, there for as long as it records
  ///
  /// In en, this message translates to:
  /// **'A Linux program is using the microphone'**
  String get linuxMicrophoneTitle;

  /// Text of a notification that leads to Settings → Linux
  ///
  /// In en, this message translates to:
  /// **'Open this to turn the microphone off for Linux programs.'**
  String get linuxMicrophoneNotice;

  /// Settings → Linux: a switch. Chromium, the browser, and programs built on it then start, without the protection that keeps web pages apart from the rest (its sandbox)
  ///
  /// In en, this message translates to:
  /// **'Chromium without its sandbox'**
  String get linuxSandbox;

  /// Search words for the setting Chromium without its sandbox, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'chromium chrome electron browser root no-sandbox sandbox security falkon'**
  String get linuxSandboxKeywords;

  /// Settings → Linux, under the switch Chromium without its sandbox
  ///
  /// In en, this message translates to:
  /// **'Chromium doesn\'t start in Debian on its own, and neither do the many chat apps and code editors built on it: they refuse to run as root, as everything here does. Turn this on and they start, but without the sandbox that keeps a harmful web page away from the rest. Such a page could then reach whatever Otter can, such as your notes and the files Otter has access to. Firefox starts without this. It counts for programs and Terminals you open from now on.'**
  String get linuxSandboxBody;

  /// Settings → Linux: a heading. Android closes some of the programs an app runs when there are too many
  ///
  /// In en, this message translates to:
  /// **'Android\'s limit on programs'**
  String get linuxLimit;

  /// Search words for the part Android's limit on programs, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'phantom process killer killed closed crash developer options child process restrictions'**
  String get linuxLimitKeywords;

  /// Settings → Linux, under Android's limit on programs. Developer options, Disable child process restrictions, Build number and About phone are Android's own names, as its settings show them in this language
  ///
  /// In en, this message translates to:
  /// **'Android lets apps run {count, plural, other{{count} extra processes}} in all, and a browser alone can take ten. Past that it closes some, and a Linux program ends without saving your work. You can turn the limit off: in Developer options, turn on Disable child process restrictions. If there are no Developer options yet, press Build number seven times in Settings → About phone.'**
  String linuxLimitBody(int count);

  /// A button that opens that page of Android's settings
  ///
  /// In en, this message translates to:
  /// **'Open Developer options'**
  String get linuxLimitOpen;

  /// Title of a notification, before Android closes some of them
  ///
  /// In en, this message translates to:
  /// **'Many programs are open'**
  String get linuxLimitNearTitle;

  /// Text of a notification that leads to Settings → Linux
  ///
  /// In en, this message translates to:
  /// **'Android may close programs if more open, and unsaved work is lost. Open this to turn its limit off.'**
  String get linuxLimitNearBody;

  /// Title of a notification
  ///
  /// In en, this message translates to:
  /// **'Android closed a Linux program'**
  String get linuxLimitKilledTitle;

  /// Text of a notification that leads to Settings → Linux
  ///
  /// In en, this message translates to:
  /// **'Too many were open, or the device ran out of memory. Open this to see how to turn Android\'s limit off.'**
  String get linuxLimitKilledBody;

  /// Settings → Linux: the item that updates Debian and the programs in it
  ///
  /// In en, this message translates to:
  /// **'Updates for Debian'**
  String get linuxUpdates;

  /// Search words for the Updates for Debian setting, separated by spaces
  ///
  /// In en, this message translates to:
  /// **'apt upgrade update security fixes patches new versions'**
  String get linuxUpdatesKeywords;

  /// Settings → Linux, above the Update Debian button. apt upgrade is a command
  ///
  /// In en, this message translates to:
  /// **'Gets the security fixes and newer versions of Debian and the programs you installed in it, as apt upgrade does in the Terminal.'**
  String get linuxUpdatesBody;

  /// Button: downloads and installs Debian's updates (verb)
  ///
  /// In en, this message translates to:
  /// **'Update Debian'**
  String get linuxUpdate;

  /// Settings → Linux, while it looks for updates and downloads them
  ///
  /// In en, this message translates to:
  /// **'Downloading updates…'**
  String get linuxUpdatesDownloading;

  /// Settings → Linux, while the downloaded updates are installed. It can't be cancelled now
  ///
  /// In en, this message translates to:
  /// **'Installing updates…'**
  String get linuxUpdatesInstalling;

  /// Settings → Linux, after updating Debian
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No updates right now.} =1{Updated 1 package. Programs that were open get it once you open them again.} other{Updated {count} packages. Programs that were open get them once you open them again.}}'**
  String linuxUpdatesDone(int count);

  /// Settings → Linux, when updating failed; apt's last lines follow
  ///
  /// In en, this message translates to:
  /// **'Debian wasn\'t updated. apt said:'**
  String get linuxUpdatesFailed;

  /// Title of the notification while the person is in another app
  ///
  /// In en, this message translates to:
  /// **'Updating Debian'**
  String get linuxUpdatesNotice;

  /// Title of the notification with the progress, while the person is in another app
  ///
  /// In en, this message translates to:
  /// **'Installing Debian'**
  String get linuxNotice;

  /// Shown over the Terminal while files are dragged over it that are in none of the folders of the device that Debian can see
  ///
  /// In en, this message translates to:
  /// **'Debian doesn\'t have this folder. Turn it on in Settings → Linux.'**
  String get terminalNotShared;
}

class _RuntimeLocalizationsDelegate
    extends LocalizationsDelegate<RuntimeLocalizations> {
  const _RuntimeLocalizationsDelegate();

  @override
  Future<RuntimeLocalizations> load(Locale locale) {
    return SynchronousFuture<RuntimeLocalizations>(
      lookupRuntimeLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_RuntimeLocalizationsDelegate old) => false;
}

RuntimeLocalizations lookupRuntimeLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return RuntimeLocalizationsEn();
    case 'vi':
      return RuntimeLocalizationsVi();
  }

  throw FlutterError(
    'RuntimeLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
