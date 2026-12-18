import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_desktop/l10n/l10n.dart';
import 'package:otter_desktop/services/services.dart';
import 'package:otter_runtime/otter_runtime.dart';

/// Owns a single Otter desktop, including the store passed at construction.
/// Each launch gets a separate draft. Reopening a saved layout creates fresh
/// surfaces and cannot recover the text of a closed draft.
class DesktopViewModel implements ApplicationProvider {
  DesktopViewModel(
    this.storage, {
    Iterable<FileSource>? sources,
    this.openFile,
    BatteryBackend? battery,
    DateTime Function()? clock,
    this.settingsSections = const [],
    this.runtime,
    this.moreApps,
  }) : fileWorkspace = FileWorkspace(
         sources: sources ?? [DocumentLibrary()],
         snapshot: storage.files,
       ),
       status = battery == null ? null : DeviceStatus(battery),
       _clock = clock ?? DateTime.now,
       preferences = DesktopPreferences(
         snapshot: storage.preferences,
         accent: DesktopAccent.mint,
       ) {
    preferences.addListener(_savePreferences);
    fileWorkspace.addListener(_saveFiles);
    controller = DesktopController(this, store: storage);
    notifications = MemoryNotifications(onAction: _onAction);
    storage.addListener(_reportStorage);
    _reportStorage();
  }

  static const notes = AppId('notes');
  static const files = AppId('files');
  static const settings = AppId('settings');
  static const terminal = AppId('terminal');

  /// The one notice about saving, replaced as the storage state changes.
  static const storageNotice = NotificationId('storage');
  static const retry = 'retry';

  final DesktopStorage storage;
  final DesktopPreferences preferences;

  /// What the Terminal runs commands with. Null leaves the Terminal out.
  final LinuxRuntime? runtime;

  /// Apps from elsewhere in Otter that come and go, such as Linux programs'
  /// windows. Their windows are theirs to fill.
  final ApplicationProvider? moreApps;

  /// Pages other parts of Otter add to Settings, such as the monitor's.
  final List<SettingsSection> settingsSections;

  /// Every place Files can show, with pins and view settings that persist.
  final FileWorkspace fileWorkspace;

  /// Opens a file in another app. Null, or a false result, previews it.
  final FileOpener? openFile;
  late final DesktopController controller;

  /// Otter's own notices. Selecting one opens Settings.
  late final MemoryNotifications notifications;

  /// The device battery, or `null` where the platform reports none.
  final DeviceStatus? status;
  final DateTime Function() _clock;
  String _initialDraft = '';

  /// Read again each time the desktop shows them, so the names follow the
  /// language on screen.
  @override
  Iterable<Application> get applications => [
    if (fileWorkspace.sources.isNotEmpty)
      Application(files, 'Files', titleOf: () => otterDesktopL10n().appFiles),
    Application(
      notes,
      'Notes',
      multiple: true,
      titleOf: () => otterDesktopL10n().appNotes,
    ),
    Application(
      settings,
      'Settings',
      titleOf: () => otterDesktopL10n().appSettings,
    ),
    if (runtime != null)
      Application(
        terminal,
        'Terminal',
        multiple: true,
        titleOf: () => otterDesktopL10n().appTerminal,
      ),
    ...?moreApps?.applications,
  ];

  void start() {
    if (preferences.restoreOnStart) {
      controller.restoreLayout();
    }
    if (controller.windows.isNotEmpty) {
      return;
    }

    if (controller.workArea.width >= 840) {
      _initialDraft = otterDesktopL10n().notesWelcome;
    }
    controller.openWorkspace(notes, companion: files);
  }

  /// Called after the preferences are saved, so another engine showing a
  /// desktop can read them again.
  VoidCallback? onPreferencesSaved;
  bool _applying = false;

  void _savePreferences() {
    if (_applying) return;
    storage.savePreferences(preferences);
    onPreferencesSaved?.call();
  }

  /// Takes the preferences another engine saved, without saving them back.
  Future<void> reloadPreferences() async {
    await storage.flush();
    final snapshot = await storage.reloadPreferences();
    if (snapshot == null || snapshot == preferences.encode()) return;
    _applying = true;
    try {
      preferences.apply(snapshot);
    } finally {
      _applying = false;
    }
  }

  /// Runs the desktop command named [id], such as `launcher`, as if its
  /// shortcut was pressed.
  void runCommand(String id) {
    if (DesktopCommand.values.asNameMap()[id] case final command?) {
      controller.runCommand(command);
    }
  }

  // Status changes and new sources notify too, but only pins and view
  // settings are saved.
  late String _savedFiles = fileWorkspace.encode();

  void _saveFiles() {
    final next = fileWorkspace.encode();
    if (next == _savedFiles) return;
    _savedFiles = next;
    storage.saveFiles(next);
  }

  // A notification keeps the language it was posted in, like a message in
  // an inbox.
  void _reportStorage() {
    final l10n = otterDesktopL10n();
    final (title, body, actions) = switch (storage.state) {
      StorageState.ready => (null, null, const <NotificationAction>[]),
      StorageState.temporary => (
        l10n.storageTemporaryTitle,
        l10n.storageTemporaryBody,
        const <NotificationAction>[],
      ),
      StorageState.writeFailed => (
        l10n.storageWriteFailedTitle,
        l10n.storageWriteFailedBody,
        [NotificationAction(retry, l10n.storageTryAgain)],
      ),
    };
    if (title == null || body == null) {
      notifications.dismiss(storageNotice);
      return;
    }
    notifications.post(
      DesktopNotification(
        id: storageNotice,
        app: settings,
        appName: 'Otter',
        time: _clock(),
        lines: [(title: title, body: body)],
        actions: actions,
      ),
    );
  }

  void _onAction(DesktopNotification item, String action) {
    if (item.id == storageNotice && action == retry) {
      unawaited(storage.flush());
    }
  }

  void _editCopy(String text) {
    _initialDraft = text;
    controller.open(notes);
  }

  void openSettings() {
    controller.open(settings);
  }

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    switch (app) {
      case notes:
        final initial = _initialDraft;
        _initialDraft = '';
        return WindowSurface(
          DesktopTextEditor(
            initialText: initial,
            onNew: () => controller.open(notes),
          ),
        );
      case files:
        return WindowSurface(
          DesktopFileBrowser(
            workspace: fileWorkspace,
            onOpenFile: openFile,
            onEditCopy: _editCopy,
          ),
          islands: true,
        );
      case settings:
        return WindowSurface(
          DesktopSettings(
            controller: controller,
            preferences: preferences,
            allowStartupRestore: true,
            allowNotifications: true,
            sections: settingsSections,
          ),
          islands: true,
        );
      case terminal when runtime != null:
        final session = TerminalViewModel(runtime!);
        final title = ValueNotifier('');
        final surface = WindowSurface(
          TerminalPage(model: session, title: title),
          onDispose: session.dispose,
        );
        // The window shows the folder commands run in.
        title.addListener(() => surface.title.value = title.value);
        return surface;
      default:
        final more = moreApps;
        if (more != null && more.applications.any((each) => each.id == app)) {
          return more.launch(app, window);
        }
        throw UnsupportedError('Unknown application');
    }
  }

  void dispose() {
    storage.removeListener(_reportStorage);
    notifications.dispose();
    status?.dispose();
    controller.dispose();
    preferences.removeListener(_savePreferences);
    preferences.dispose();
    fileWorkspace.removeListener(_saveFiles);
    fileWorkspace.dispose();
    storage.dispose();
  }
}
