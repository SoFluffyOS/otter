// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'updates_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class UpdatesLocalizationsEn extends UpdatesLocalizations {
  UpdatesLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get updatesPage => 'Updates';

  @override
  String get updatesVersion => 'Version';

  @override
  String get updatesVersionKeywords =>
      'version update upgrade new release install download check github changelog';

  @override
  String updatesHave(String version) {
    return 'You have Otter $version.';
  }

  @override
  String get updatesChecking => 'Asking GitHub for the newest version…';

  @override
  String updatesLatest(String version) {
    return 'Otter $version is the newest version.';
  }

  @override
  String updatesOut(String release, String version) {
    return 'Otter $release is out. You have $version. Installing it closes Otter and everything open in it. Your notes, files and settings stay.';
  }

  @override
  String updatesOutByHand(String release, String version) {
    return 'Otter $release is out. You have $version.';
  }

  @override
  String updatesDownloading(String release) {
    return 'Downloading Otter $release. You can go on working meanwhile.';
  }

  @override
  String get updatesVerifying => 'Checking the download';

  @override
  String updatesConfirming(String release) {
    return 'Android asks whether to install Otter $release. Otter closes for it: open it again if it doesn\'t come back by itself. The first time, Android also wants you to allow Otter to install apps.';
  }

  @override
  String get updatesCheckNow => 'Check now';

  @override
  String get updatesInstall => 'Install';

  @override
  String get updatesStop => 'Stop';

  @override
  String get updatesAskAgain => 'Ask again';

  @override
  String get updatesTryAgain => 'Try again';

  @override
  String get updatesDownloadPage => 'Download page';

  @override
  String updatesWhatsNew(String release) {
    return 'What\'s new in Otter $release';
  }

  @override
  String get updatesNoNotes => 'This version came without notes.';

  @override
  String get updatesChecks => 'Check for updates';

  @override
  String get updatesChecksDetail =>
      'Once a day, Otter asks GitHub for its newest version. GitHub sees your internet address, as any website does, and nothing else about you. Nothing is installed unless you say so.';

  @override
  String updatesNoticeTitle(String release) {
    return 'Otter $release is out';
  }

  @override
  String get updatesNoticeBody =>
      'See what\'s new, and get it, in Settings → Updates.';

  @override
  String get updatesProblemCheck =>
      'GitHub couldn\'t be reached. Check the connection and try again.';

  @override
  String get updatesProblemDownload =>
      'The download didn\'t finish. Check the connection and try again: Otter goes on where it stopped.';

  @override
  String get updatesProblemSpace =>
      'There isn\'t enough free space for the update.';

  @override
  String get updatesProblemChecksum =>
      'The download doesn\'t match the checksum on GitHub, so Otter deleted it. Nothing was installed.';

  @override
  String get updatesProblemMissing =>
      'This version has no file for this device yet. Try again later.';

  @override
  String get updatesProblemInstall =>
      'Android didn\'t install the update. Try again, or get it from the download page.';
}
