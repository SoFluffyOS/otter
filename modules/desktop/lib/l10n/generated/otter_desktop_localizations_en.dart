// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'otter_desktop_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class OtterDesktopLocalizationsEn extends OtterDesktopLocalizations {
  OtterDesktopLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appFiles => 'Files';

  @override
  String get appNotes => 'Notes';

  @override
  String get appSettings => 'Settings';

  @override
  String get appTerminal => 'Terminal';

  @override
  String get trayAbout => 'About Otter';

  @override
  String get trayTemporary => 'Settings apply to this session only';

  @override
  String get trayWriteFailed => 'Some changes could not be saved';

  @override
  String trayStatusLabel(String status) {
    return 'Otter. $status';
  }

  @override
  String get aboutLicenses => 'Licenses';

  @override
  String get aboutSettings => 'Settings';

  @override
  String get aboutDone => 'Done';

  @override
  String get aboutTagline => 'Local desktop preview';

  @override
  String get aboutIntro =>
      'Browse offline samples in Files. Edit a copy in Notes or start a new draft with the plus button. Closing a note or exiting Otter clears the text.';

  @override
  String get aboutStorageReady =>
      'Preferences and saved window layouts stay on this device. No account is needed.';

  @override
  String get aboutStorageTemporary =>
      'Device storage is unavailable. Settings and layouts will last for this session only.';

  @override
  String get aboutStorageWriteFailed => 'Some changes could not be saved.';

  @override
  String get aboutRetrySaving => 'Retry saving';

  @override
  String get aboutLicense =>
      'Otter is free software under the GNU General Public License, version 3. Parts it includes keep their own licenses, listed under Licenses.';

  @override
  String get licensesTitle => 'Licenses';

  @override
  String get licensesClose => 'Close';

  @override
  String get licensesSearch => 'Search packages';

  @override
  String get licensesLoadFailed => 'Could not load licenses';

  @override
  String get licensesLoading => 'Loading licenses';

  @override
  String get licensesNoMatch => 'No matching packages';

  @override
  String get notesWelcome =>
      'Welcome to Otter\n\nWrite a note here, or choose Edit a copy in Files to start from a text file. Open a second note with the plus button.\n\nMove a window by its title. Drag to an edge to place it beside another window.\n\nDrafts stay in memory until you close the window or exit Otter.';

  @override
  String get storageTemporaryTitle => 'Settings last until you close Otter';

  @override
  String get storageTemporaryBody =>
      'Otter couldn\'t open its saved setup, so changes stay in this session.';

  @override
  String get storageWriteFailedTitle => 'Some changes weren\'t saved';

  @override
  String get storageWriteFailedBody =>
      'Otter keeps them for now and tries again with your next change.';

  @override
  String get storageTryAgain => 'Try again';

  @override
  String get filesSamples => 'Samples';

  @override
  String get filesThisPhone => 'This phone';

  @override
  String get filesHome => 'Home';

  @override
  String get installsChannel => 'Installs';
}
