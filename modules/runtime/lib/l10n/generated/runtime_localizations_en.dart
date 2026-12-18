// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'runtime_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RuntimeLocalizationsEn extends RuntimeLocalizations {
  RuntimeLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get terminalNativeAndroid => 'Android\'s own tools';

  @override
  String get terminalNativeWindows => 'Windows\' command prompt';

  @override
  String get terminalNativeOther => 'this computer\'s shell';

  @override
  String get terminalNoRuntime => 'nothing';

  @override
  String get terminalUnavailableBrowser =>
      'The terminal needs Otter on a phone or computer. A browser can\'t run commands.';

  @override
  String get terminalDebianMissing => 'Debian isn\'t installed.';

  @override
  String terminalIntroHome(String runtime) {
    return 'Commands run with $runtime, starting in its home folder, /root. Programs that ask for typed input aren\'t supported yet.\n\nUp and Down recall earlier commands. Ctrl + C stops one, Ctrl + L clears.';
  }

  @override
  String terminalIntroOtter(String runtime) {
    return 'Commands run with $runtime, starting in Otter\'s own folder. Programs that ask for typed input aren\'t supported yet.\n\nUp and Down recall earlier commands. Ctrl + C stops one, Ctrl + L clears.';
  }

  @override
  String get terminalRunning => 'Running…';

  @override
  String get terminalTypeCommand => 'Type a command';

  @override
  String get terminalStop => 'Stop (Ctrl+C)';

  @override
  String get terminalClear => 'Clear (Ctrl+L)';

  @override
  String terminalDroppedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '… $count earlier lines not kept',
      one: '… 1 earlier line not kept',
    );
    return '$_temp0';
  }

  @override
  String get terminalStopped => 'Stopped';

  @override
  String terminalExitCode(String code) {
    return 'Ended with code $code';
  }

  @override
  String get linuxDebianKeywords =>
      'linux debian proot apt packages install remove download size storage';

  @override
  String get linuxTerminalUses => 'Terminal uses';

  @override
  String get linuxTerminalUsesKeywords =>
      'runtime shell device tools toybox debian';

  @override
  String get linuxAbout => 'About Debian in Otter';

  @override
  String get linuxAboutKeywords =>
      'license gpl source proot dns name servers privacy';

  @override
  String linuxAboutBody(String source, String nameservers) {
    return 'Packages come unchanged from $source, and each keeps its own license, listed in /usr/share/doc inside Debian. Otter runs them with PRoot, which is free software under the GNU GPL, version 2. PRoot is not a security boundary: programs in Debian can reach Otter\'s own files. Your shared storage is not visible inside. Debian looks up names through $nameservers; edit /etc/resolv.conf inside Debian to change that. A Terminal opened after you change these settings uses the new choice.';
  }

  @override
  String get linuxIntro =>
      'Run Linux programs and install more with apt in the Terminal. Otter downloads Debian 13 from Debian\'s own servers and runs it without root access. Nothing is downloaded until you continue.';

  @override
  String get linuxCheckSize => 'Check download size';

  @override
  String get linuxReadingList => 'Reading Debian\'s package list…';

  @override
  String get linuxCancel => 'Cancel';

  @override
  String linuxPlan(int count, String download, String installed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count packages: $download to download, about $installed on this device.',
      one: '1 package: $download to download, about $installed on this device.',
    );
    return '$_temp0';
  }

  @override
  String get linuxInstall => 'Install Debian';

  @override
  String linuxInstalled(
    int count,
    String release,
    String architecture,
    String date,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$release for $architecture, installed $date with $count packages. Use apt in the Terminal to add more.',
      one:
          '$release for $architecture, installed $date with 1 package. Use apt in the Terminal to add more.',
    );
    return '$_temp0';
  }

  @override
  String get linuxRemove => 'Remove Debian';

  @override
  String get linuxRemoving => 'Removing Debian…';

  @override
  String get linuxTryRemovingAgain => 'Try removing again';

  @override
  String get linuxTryAgain => 'Try again';

  @override
  String get linuxDismiss => 'Dismiss';

  @override
  String get linuxStepPackageList => 'Reading the package list';

  @override
  String get linuxStepDownload => 'Downloading';

  @override
  String get linuxStepUnpack => 'Unpacking';

  @override
  String get linuxStepConfigure => 'Setting up';

  @override
  String get linuxStepFinish => 'Finishing';

  @override
  String linuxStepPercent(String step, String percent) {
    return '$step, $percent %';
  }

  @override
  String get linuxActivityStarting => 'Starting';

  @override
  String linuxActivityDownloadingFrom(String mirror) {
    return 'Downloading from $mirror';
  }

  @override
  String linuxActivityDownloading(String package) {
    return 'Downloading $package';
  }

  @override
  String linuxActivityUnpacking(String package) {
    return 'Unpacking $package';
  }

  @override
  String linuxActivitySettingUp(String package) {
    return 'Setting up $package';
  }

  @override
  String get linuxActivityFinishing => 'Finishing';

  @override
  String get linuxRemoveTitle => 'Remove Debian?';

  @override
  String get linuxRemoveConfirm => 'Remove';

  @override
  String get linuxRemoveBody =>
      'Everything inside Debian is deleted, including programs you added and files in its folders. Terminals that use it stop working.';

  @override
  String linuxMegabytes(String size) {
    return '$size MB';
  }

  @override
  String get linuxProblemUnreachable =>
      'Debian\'s servers couldn\'t be reached. Check the connection and try again.';

  @override
  String get linuxProblemTimeout =>
      'Debian\'s servers stopped answering. Check the connection and try again.';

  @override
  String get linuxProblemServerError =>
      'Debian\'s servers answered with an error.';

  @override
  String linuxProblemNoPackages(String architecture) {
    return 'This mirror has no Debian packages for $architecture.';
  }

  @override
  String linuxProblemSpace(String size, String free) {
    return 'There isn\'t enough free space. Debian needs about $size, and $free is free.';
  }

  @override
  String get linuxProblemSignature =>
      'Debian\'s list of packages isn\'t signed with Debian\'s key, so Otter didn\'t use it.';

  @override
  String linuxProblemChecksum(String file) {
    return 'A file from Debian didn\'t match its checksum: $file';
  }

  @override
  String linuxProblemUnpack(String package) {
    return 'Couldn\'t unpack $package.';
  }

  @override
  String linuxProblemSetup(String code) {
    return 'Setting up Debian failed (exit code $code).';
  }

  @override
  String linuxProblemMissingPackage(String names) {
    return 'Debian has no package for $names.';
  }

  @override
  String get linuxProblemRemove => 'Debian couldn\'t be removed.';

  @override
  String get linuxProblemUnexpected => 'Something went wrong.';

  @override
  String get linuxWindows => 'Programs with windows';

  @override
  String get linuxWindowsKeywords =>
      'apps gui gtk wayland x11 xwayland libraries launcher';

  @override
  String get linuxWindowsMissing =>
      'Linux programs with windows open as Otter windows, and the ones you install show in the launcher. Most need GTK, icons and a font, and older ones the X server Xwayland. Otter installs them with apt from Debian\'s servers.';

  @override
  String get linuxWindowsInstall => 'Install libraries';

  @override
  String get linuxWindowsInstalling => 'Installing libraries…';

  @override
  String get linuxWindowsInstalled =>
      'Libraries installed. Programs you install with apt in the Terminal, such as mousepad, show in the launcher.';

  @override
  String get linuxWindowsFailed =>
      'The libraries weren\'t installed. apt said:';
}
