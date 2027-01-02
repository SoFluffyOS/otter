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
      'Browse your files, run programs, and write notes that are saved as you type.';

  @override
  String get aboutIntroMemory =>
      'Browse offline samples in Files. Edit a copy in Notes or start a new draft with the plus button. Closing a note or exiting Otter clears the text.';

  @override
  String get aboutStorageReady =>
      'Otter doesn\'t send your notes, settings or window layouts anywhere by itself. No account is needed.';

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
  String get notesOpen => 'Open a note';

  @override
  String get notesNoOther => 'No other notes';

  @override
  String get notesSaved => 'Saved as you type';

  @override
  String notesSavedHint(String folder) {
    return 'Each note is a text file in the folder $folder in Files.';
  }

  @override
  String get notesSavedFileHint =>
      'What you type goes into this file. Undo takes it back.';

  @override
  String get notesNotText =>
      'Notes can\'t open this file: it\'s larger than 500 KB, or not plain text.';

  @override
  String get notesNotSaved => 'Not saved';

  @override
  String get notesNotSavedHint =>
      'Otter can\'t write this note. Check that there is free space.';

  @override
  String get notesNotSavedTitle => 'This note isn\'t saved';

  @override
  String get notesNotSavedBody =>
      'Otter can\'t write it. Check that there is free space, or copy the text elsewhere. Closing the window again discards the changes.';

  @override
  String get notesWelcome =>
      'Welcome to Otter\n\nWrite a note here, or open a text file in Files to edit it. Open a second note with the plus button.\n\nMove a window by its title. Drag to an edge to place it beside another window.\n\nNotes are saved as you type, and are text files in Files.';

  @override
  String get notesWelcomeMemory =>
      'Welcome to Otter\n\nWrite a note here, or choose Edit a copy in Files to start from a text file. Open a second note with the plus button.\n\nMove a window by its title. Drag to an edge to place it beside another window.\n\nDrafts stay in memory until you close the window or exit Otter.';

  @override
  String get screenshotSaved => 'Screenshot saved';

  @override
  String get screenshotSavedBody =>
      'It is in Pictures, in the folder Screenshots.';

  @override
  String get screenshotFailed => 'The screenshot couldn\'t be saved';

  @override
  String get screenshotFailedBody =>
      'Check that there is free space on the phone.';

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
  String get filesAndroidApp => 'Android app…';

  @override
  String get filesNoAndroidApp => 'No app on your phone opens this file';

  @override
  String get filesCantShare => 'Android couldn\'t share these files';

  @override
  String get filesSystemProgram => 'The system\'s program';

  @override
  String get filesNoSystemProgram =>
      'No program on this computer opens this file';

  @override
  String get filesHome => 'Home';

  @override
  String get installsChannel => 'Installs and file work';

  @override
  String get backupPage => 'Backup';

  @override
  String get backupNotes => 'Back up notes and settings';

  @override
  String get backupKeywords =>
      'google account cloud copy restore new phone transfer reinstall';

  @override
  String get backupDetail =>
      'Android then copies them to your Google Account, or straight to a new phone, as long as Android\'s own backup is on. Debian, Windows and your other files stay out. Turning this off doesn\'t delete a copy already made.';

  @override
  String get runningChannel => 'Running programs';

  @override
  String get runningTitle => 'Your programs keep running';

  @override
  String get runningBody => 'Open Otter to get back to them.';

  @override
  String get runningStayAwake => 'Keep awake';

  @override
  String get runningAwakeBody =>
      'They go on with the screen off too, which uses more battery.';

  @override
  String get runningSleep => 'Let it sleep';
}
