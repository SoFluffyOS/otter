// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'windows_apps_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class WindowsAppsLocalizationsEn extends WindowsAppsLocalizations {
  WindowsAppsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get windowsExplorer => 'File Explorer';

  @override
  String get windowsNotepad => 'Notepad';

  @override
  String get windowsCommandPrompt => 'Command Prompt';

  @override
  String get windowsStarting => 'Starting Windows…';

  @override
  String windowsProgramStarting(String name) {
    return 'Starting $name…';
  }

  @override
  String windowsNoWindow(String name) {
    return '$name hasn\'t opened a window. It may still do so, or it can\'t run here.';
  }

  @override
  String windowsNoProgram(String name) {
    return 'Windows has no program for $name. Install one, or open the file with an app on your phone.';
  }

  @override
  String get windowsBadName =>
      'Windows can\'t open a file with a name like this. Characters such as : and ? aren\'t allowed there, nor is a dot or a space at the end. Rename it first.';

  @override
  String get windowsLost =>
      'Windows stopped. Close this window and start the program again.';

  @override
  String windowsMissing(String name, String file) {
    return '$name can\'t start: Windows has no $file. It may come with the program, or with something the program needs first.';
  }

  @override
  String windowsMissingRuntime(String name, String file, String size) {
    return '$name can\'t start: Windows has no $file. It\'s part of Microsoft\'s Visual C++ runtime, which many programs need. Otter can download it from Microsoft ($size) and install it. By going on you accept Microsoft\'s license for it.';
  }

  @override
  String get windowsRuntimeInstall => 'Install';

  @override
  String get windowsRuntimeDownloading => 'Downloading the Visual C++ runtime';

  @override
  String get windowsRuntimeInstalling =>
      'Installing the Visual C++ runtime. This can take a minute.';

  @override
  String windowsRepaired(String name) {
    return 'The Visual C++ runtime is installed. Start $name again.';
  }

  @override
  String get windowsProblemRuntime =>
      'Microsoft\'s installer couldn\'t install the runtime.';

  @override
  String windowsMegabytes(String size) {
    return '$size MB';
  }

  @override
  String get windowsKeyboard => 'On-screen keyboard';

  @override
  String get windowsPrograms => 'Windows programs';

  @override
  String get windowsProgramsKeywords =>
      'windows exe program app microsoft install remove download size storage pocketnt';

  @override
  String windowsIntro(
    String download,
    String needed,
    String installed,
    String terms,
  ) {
    return 'Run Windows programs, each in an Otter window. Otter downloads Windows 11 in English from Microsoft: $download. Installing needs $needed of free space, and Windows takes about $installed afterwards. By going on you accept Microsoft\'s terms for using Windows: $terms';
  }

  @override
  String get windowsInstall => 'Download and install';

  @override
  String windowsPaused(String done, String total) {
    return '$done of $total is downloaded. Going on starts from there.';
  }

  @override
  String get windowsGoOn => 'Continue';

  @override
  String get windowsDiscard => 'Delete download';

  @override
  String get windowsDownloading =>
      'Downloading Windows. You can use other apps meanwhile.';

  @override
  String get windowsChecking => 'Checking the download';

  @override
  String get windowsUnpacking =>
      'Unpacking Windows. You can use other apps meanwhile.';

  @override
  String get windowsNotice => 'Installing Windows';

  @override
  String windowsAmount(String done, String total) {
    return '$done of $total';
  }

  @override
  String get windowsPause => 'Stop';

  @override
  String windowsInstalled(String build, String date) {
    return 'Windows 11, build $build, installed on $date. Its programs are in the launcher.';
  }

  @override
  String get windowsRunning =>
      'Windows is running. It stops by itself a while after its last window closes.';

  @override
  String get windowsStop => 'Stop Windows';

  @override
  String get windowsRemove => 'Remove Windows';

  @override
  String get windowsRemoving => 'Removing Windows…';

  @override
  String get windowsRemoveTitle => 'Remove Windows?';

  @override
  String get windowsRemoveBody =>
      'Everything in Windows is deleted, including the programs you installed and the files in its folders. Windows programs that are open end without saving.';

  @override
  String get windowsRemoveConfirm => 'Remove';

  @override
  String get windowsCancel => 'Cancel';

  @override
  String get windowsTryAgain => 'Try again';

  @override
  String get windowsDismiss => 'Dismiss';

  @override
  String get windowsUnfit =>
      'This device can\'t run Windows programs. They need memory pages of 4 KB, and this device\'s are larger.';

  @override
  String get windowsAbout => 'About Windows in Otter';

  @override
  String get windowsAboutKeywords =>
      'license gpl source pocketnt microsoft terms privacy';

  @override
  String windowsAboutBody(String host, String terms) {
    return 'Windows comes unchanged from $host, Microsoft\'s own server, and is checked before it\'s used. Microsoft\'s terms apply to it: $terms. Otter isn\'t made or endorsed by Microsoft. An engine based on PocketNT, free software under the GNU GPL, version 3, runs the programs without a virtual machine. It isn\'t a security boundary: a Windows program can read Otter\'s own files and use the network. Only run programs you trust.';
  }

  @override
  String get windowsProblemUnreachable =>
      'Microsoft\'s server couldn\'t be reached. Check the connection and try again.';

  @override
  String get windowsProblemTimeout =>
      'Microsoft\'s server stopped answering. Check the connection and try again.';

  @override
  String get windowsProblemServer =>
      'Microsoft\'s server answered with an error.';

  @override
  String windowsProblemSpace(String needed, String free) {
    return 'Not enough free space. Installing needs $needed, and $free is free.';
  }

  @override
  String get windowsProblemChecksum =>
      'The download isn\'t the file Microsoft made, so Otter deleted it.';

  @override
  String get windowsProblemUnpack => 'Windows couldn\'t be unpacked.';

  @override
  String get windowsProblemRemove => 'Windows couldn\'t be removed.';

  @override
  String get windowsProblemUnexpected => 'Something went wrong.';

  @override
  String windowsGigabytes(String size) {
    return '$size GB';
  }
}
