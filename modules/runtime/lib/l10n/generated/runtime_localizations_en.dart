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
  String get terminalKeyLeft => 'Left arrow';

  @override
  String get terminalKeyUp => 'Up arrow';

  @override
  String get terminalKeyDown => 'Down arrow';

  @override
  String get terminalKeyRight => 'Right arrow';

  @override
  String get terminalWholeWords => 'Type whole words';

  @override
  String get terminalMenu => 'Terminal menu';

  @override
  String get terminalCopy => 'Copy';

  @override
  String get terminalPaste => 'Paste';

  @override
  String get terminalSelectAll => 'Select all';

  @override
  String get terminalEnded => 'The shell ended.';

  @override
  String terminalExitCode(String code) {
    return 'The shell ended with code $code.';
  }

  @override
  String terminalFailed(String reason) {
    return 'The shell couldn\'t start: $reason';
  }

  @override
  String get terminalRestart => 'Start again';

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
    return 'Packages come unchanged from $source, and each keeps its own license, listed in /usr/share/doc inside Debian. Otter runs them with PRoot, which is free software under the GNU GPL, version 2. PRoot is not a security boundary: a program that sets out to can reach whatever Otter can. The device\'s folders show inside only where you turn them on. Debian looks up names through $nameservers; edit /etc/resolv.conf inside Debian to change that. A Terminal opened after you change these settings uses the new choice.';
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
  String get linuxShared => 'This device\'s folders in Debian';

  @override
  String get linuxSharedKeywords =>
      'share files storage downloads documents pictures sdcard mount';

  @override
  String linuxSharedBody(String folder) {
    return 'The folders you turn on show in $folder. Programs in Debian can then read, change and delete what is in them, and browsers save to Downloads when it\'s on. Terminals and programs that are open already don\'t notice.';
  }

  @override
  String get linuxSharedNoAccess =>
      'The phone\'s own folders show here once Otter has access to them.';

  @override
  String get linuxSharedAllow => 'Allow access';

  @override
  String get linuxWindows => 'Programs with windows';

  @override
  String get linuxWindowsKeywords =>
      'apps gui gtk wayland x11 xwayland sound audio pulseaudio libraries launcher';

  @override
  String get linuxWindowsMissing =>
      'Linux programs with windows open as Otter windows, and the ones you install show in the launcher. Most need GTK, icons and a font, older ones the X server Xwayland, and all of them PulseAudio for sound. Otter installs them with apt from Debian\'s servers.';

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

  @override
  String get linuxSharp => 'Sharp X11 programs';

  @override
  String get linuxSharpKeywords =>
      'blurry text scale dpi pixels small xwayland x11 old';

  @override
  String get linuxSharpBody =>
      'Programs made for X11 look a little blurry on a sharp screen. Turn this on and their text is sharp, but icons can get smaller, and a program that can\'t scale itself looks small all over. Close and open the ones that are open already.';

  @override
  String get linuxGraphics => '3D on the graphics chip';

  @override
  String get linuxGraphicsKeywords =>
      'gpu opengl mesa virgl games fast fps speed acceleration webgl';

  @override
  String get linuxGraphicsBody =>
      'Games and other programs with rich 3D pictures can run several times faster. Simple ones can get a little slower. This is new: if a program looks wrong or closes by itself, turn it off again. It counts for programs and Terminals you open from now on.';

  @override
  String get linuxGraphicsFailed =>
      'Otter couldn\'t use this device\'s graphics chip, so Linux programs draw without it.';

  @override
  String get linuxMicrophone => 'Microphone for Linux programs';

  @override
  String get linuxMicrophoneKeywords =>
      'mic microphone record recording audio input voice call dictation permission';

  @override
  String get linuxMicrophoneBody =>
      'For calls, dictation and recording. Android asks you first. Every program in Debian can then listen, without asking you again, so turn it on only if you trust what you installed. Otter opens the microphone only while a program records, and shows a notification then.';

  @override
  String get linuxMicrophoneRefused =>
      'Android doesn\'t let Otter use the microphone. To allow it, open Otter\'s page in Android\'s settings, choose Permissions, then Microphone, and turn this on again.';

  @override
  String get linuxMicrophoneOpen => 'Open Android\'s settings';

  @override
  String get linuxMicrophoneTitle => 'A Linux program is using the microphone';

  @override
  String get linuxMicrophoneNotice =>
      'Open this to turn the microphone off for Linux programs.';

  @override
  String get linuxSandbox => 'Chromium without its sandbox';

  @override
  String get linuxSandboxKeywords =>
      'chromium chrome electron browser root no-sandbox sandbox security falkon';

  @override
  String get linuxSandboxBody =>
      'Chromium doesn\'t start in Debian on its own, and neither do the many chat apps and code editors built on it: they refuse to run as root, as everything here does. Turn this on and they start, but without the sandbox that keeps a harmful web page away from the rest. Such a page could then reach whatever Otter can, such as your notes and the files Otter has access to. Firefox starts without this. It counts for programs and Terminals you open from now on.';

  @override
  String get linuxLimit => 'Android\'s limit on programs';

  @override
  String get linuxLimitKeywords =>
      'phantom process killer killed closed crash developer options child process restrictions';

  @override
  String linuxLimitBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count extra processes',
    );
    return 'Android lets apps run $_temp0 in all, and a browser alone can take ten. Past that it closes some, and a Linux program ends without saving your work. You can turn the limit off: in Developer options, turn on Disable child process restrictions. If there are no Developer options yet, press Build number seven times in Settings → About phone.';
  }

  @override
  String get linuxLimitOpen => 'Open Developer options';

  @override
  String get linuxLimitNearTitle => 'Many programs are open';

  @override
  String get linuxLimitNearBody =>
      'Android may close programs if more open, and unsaved work is lost. Open this to turn its limit off.';

  @override
  String get linuxLimitKilledTitle => 'Android closed a Linux program';

  @override
  String get linuxLimitKilledBody =>
      'Too many were open, or the device ran out of memory. Open this to see how to turn Android\'s limit off.';

  @override
  String get linuxUpdates => 'Updates for Debian';

  @override
  String get linuxUpdatesKeywords =>
      'apt upgrade update security fixes patches new versions';

  @override
  String get linuxUpdatesBody =>
      'Gets the security fixes and newer versions of Debian and the programs you installed in it, as apt upgrade does in the Terminal.';

  @override
  String get linuxUpdate => 'Update Debian';

  @override
  String get linuxUpdatesDownloading => 'Downloading updates…';

  @override
  String get linuxUpdatesInstalling => 'Installing updates…';

  @override
  String linuxUpdatesDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Updated $count packages. Programs that were open get them once you open them again.',
      one: 'Updated 1 package. Programs that were open get it once you open them again.',
      zero: 'No updates right now.',
    );
    return '$_temp0';
  }

  @override
  String get linuxUpdatesFailed => 'Debian wasn\'t updated. apt said:';

  @override
  String get linuxUpdatesNotice => 'Updating Debian';

  @override
  String get linuxNotice => 'Installing Debian';

  @override
  String get terminalNotShared =>
      'Debian doesn\'t have this folder. Turn it on in Settings → Linux.';
}
