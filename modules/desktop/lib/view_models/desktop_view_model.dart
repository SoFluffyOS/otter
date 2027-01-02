import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_desktop/l10n/l10n.dart';
import 'package:otter_desktop/services/services.dart';
import 'package:otter_desktop/ui/widgets/note_editor.dart';
import 'package:otter_runtime/otter_runtime.dart';

/// Owns a single Otter desktop, including the store passed at construction.
/// Each window of Notes has a note of its own. With a [noteStore] notes are
/// kept, and a saved layout reopens the last ones; without, a closed note
/// is gone.
class DesktopViewModel implements ApplicationProvider {
  DesktopViewModel(
    this.storage, {
    Iterable<FileSource>? sources,
    this.openFile,
    this.filePrograms,
    this.shareFiles,
    this.noteStore,
    BatteryBackend? battery,
    DateTime Function()? clock,
    this.settingsSections = const [],
    this.runtime,
    this.moreApps,
    this.keepsClipboard = false,
    this.keepsScreenshots = false,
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
    notifications = MemoryNotifications(
      onOpen: _onOpen,
      onAction: _onAction,
      onReply: (item, text) async => onNotificationReply?.call(item, text),
    );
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

  /// The one notice about a note that can't be written.
  static const noteNotice = NotificationId('note');

  final DesktopStorage storage;
  final DesktopPreferences preferences;

  /// What the Terminal runs commands with. Null leaves the Terminal out.
  final LinuxRuntime? runtime;

  /// Apps from elsewhere in Otter that come and go, such as Linux programs'
  /// windows. Their windows are theirs to fill.
  final ApplicationProvider? moreApps;

  /// Whether the desktop has a history of what was copied, so its shortcut
  /// is in Settings.
  final bool keepsClipboard;

  /// Whether pictures of the desktop are kept, so their shortcut is in
  /// Settings.
  final bool keepsScreenshots;

  /// Pages other parts of Otter add to Settings, such as the monitor's.
  final List<SettingsSection> settingsSections;

  /// Takes Settings to one of [settingsSections].
  final settingsRoute = SettingsRoute();

  /// Takes Files to a folder.
  final filesRoute = FilesRoute();

  /// Every place Files can show, with pins and view settings that persist.
  final FileWorkspace fileWorkspace;

  /// Opens a file in another app. Null, or a false result, previews it.
  final FileOpener? openFile;

  /// The programs that can open a file, for Files' **Open with**.
  final FilePrograms? filePrograms;

  /// Hands files to another app. Null leaves out Files' **Share**.
  final FileSharer? shareFiles;

  /// Where notes are kept. Null keeps them in memory.
  final NoteStore? noteStore;
  late final DesktopController controller;

  /// Otter's own notices. Selecting one opens Settings.
  late final MemoryNotifications notifications;

  /// The device battery, or `null` where the platform reports none.
  final DeviceStatus? status;
  final DateTime Function() _clock;

  /// What the next window of Notes shows.
  _Draft _next = const _LastNote();

  /// The kept notes that are open, by their window.
  final _notes = <WindowId, KeptNote>{};

  /// The notes that windows are opening just now.
  final _opening = <String>{};

  /// Read again each time the desktop shows them, so the names follow the
  /// language on screen.
  @override
  Iterable<Application> get applications => [
    if (fileWorkspace.sources.isNotEmpty)
      Application(
        files,
        'Files',
        source: 'Otter',
        titleOf: () => otterDesktopL10n().appFiles,
      ),
    Application(
      notes,
      'Notes',
      source: 'Otter',
      multiple: true,
      titleOf: () => otterDesktopL10n().appNotes,
    ),
    Application(
      settings,
      'Settings',
      source: 'Otter',
      titleOf: () => otterDesktopL10n().appSettings,
    ),
    if (runtime != null)
      Application(
        terminal,
        'Terminal',
        source: 'Otter',
        multiple: true,
        titleOf: () => otterDesktopL10n().appTerminal,
      ),
    ...?moreApps?.applications,
  ];

  /// Whether [start] ran: till then nothing is open yet.
  bool _started = false;

  void start() {
    _started = true;
    // Each window of Notes gets the file it had, or one of the last notes.
    _next = const _LastNote(always: true);
    if (!preferences.restoreOnStart || !controller.restoreLayout()) {
      _lastBrowser = FileBrowserSession(storage.folders);
      _lastFiles = storage.openFiles;
      controller.restoreLayout(from: storage.session);
      _lastBrowser = null;
      _lastFiles = const [];
    }
    _next = const _LastNote();
    if (controller.windows.isNotEmpty) {
      return;
    }

    if (controller.workArea.width >= 840) {
      final l10n = otterDesktopL10n();
      _next = _LastNote(
        otherwise: noteStore == null
            ? l10n.notesWelcomeMemory
            : l10n.notesWelcome,
      );
    }
    controller.openWorkspace(notes, companion: files);
    _next = const _LastNote();
  }

  /// Keeps which windows are open, and where, for the next [start]: Android
  /// closes apps in the background without a word. On a monitor they are in
  /// places that the phone doesn't have.
  void keepSession() {
    if (!_started || _onMonitor) return;
    controller.saveLayout(to: storage.session);
    storage
      ..saveFolders(_browser.encode())
      ..saveOpenFiles([
        // In the layout's order.
        for (final window in controller.recentWindows.reversed)
          if (window.app.id == notes)
            switch (_notes[window.id]) {
              final note? when note.fileName != null => note.id,
              _ => null,
            },
      ]);
  }

  /// The folders Files has open.
  FileBrowserSession _browser = FileBrowserSession();

  /// Those it had the last time, for a window that [start] opens again.
  FileBrowserSession? _lastBrowser;

  /// The files the windows of Notes had the last time, for the ones [start]
  /// opens again, in their order.
  List<String?> _lastFiles = const [];

  bool _onMonitor = false;

  /// Where the open windows were on the screen the desktop isn't on now.
  List<LayoutRecord> _elsewhere = const [];

  /// The desktop went to a monitor, or back to the phone. The windows come
  /// along, each to where it was the last time on that screen.
  void changeScreen({required bool monitor}) {
    if (monitor == _onMonitor) return;
    _onMonitor = monitor;
    final places = _elsewhere;
    _elsewhere = [for (final window in controller.windows) window.record];
    controller.arrange(places);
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

  /// The page of Settings a notice opens, by its id.
  final _pages = <NotificationId, String>{};

  /// Shows a notice of another part of Otter. Selecting it opens Settings on
  /// the page with the id [page].
  void tell(
    NotificationId id, {
    required String title,
    required String body,
    required String page,
  }) {
    _pages[id] = page;
    notifications.post(
      DesktopNotification(
        id: id,
        app: settings,
        appName: 'Otter',
        time: _clock(),
        lines: [(title: title, body: body)],
      ),
    );
  }

  /// The file a notice is about, by its id: its source, folder and id.
  final _places = <NotificationId, (SourceId, ResourceId, ResourceId?)>{};

  /// Shows a notice about a file. Selecting it opens Files, on the file if
  /// its [folder] is given.
  void tellOfFile(
    NotificationId id, {
    required String title,
    required String body,
    required SourceId source,
    ResourceId? folder,
    ResourceId? item,
  }) {
    _places.remove(id);
    if (folder != null) _places[id] = (source, folder, item);
    notifications.post(
      DesktopNotification(
        id: id,
        app: files,
        time: _clock(),
        lines: [(title: title, body: body)],
      ),
    );
  }

  // The desktop opens Settings or Files itself, as the notice's app.
  /// Hears when the person opens a notification, or presses its button with
  /// that id.
  void Function(DesktopNotification item, String? action)? onNotification;

  /// Sends what the person answered a notification with. When it fails, the
  /// text stays there to send again.
  Future<void> Function(DesktopNotification item, String text)?
  onNotificationReply;

  /// Hears how the shell in a Terminal ended, unless its window was closed.
  void Function(int code)? onShellEnded;

  void _onOpen(DesktopNotification item) {
    onNotification?.call(item, null);
    if (_pages[item.id] case final page?) settingsRoute.show(page);
    if (_places[item.id] case (final source, final folder, final file)) {
      filesRoute.show(source, folder, item: file);
    }
  }

  void _onAction(DesktopNotification item, String action) {
    onNotification?.call(item, action);
    if (item.id == storageNotice && action == retry) {
      unawaited(storage.flush());
    }
  }

  void _editCopy(String text) => _openNotes(_NewNote(text));

  WindowId? _openNotes(_Draft draft) {
    _next = draft;
    final window = controller.open(notes);
    _next = const _LastNote();
    return window;
  }

  /// Opens the note or text file [id], or its window if it has one. False
  /// when it can't be opened.
  Future<bool> openNote(String id) async {
    for (final MapEntry(key: window, value: note) in _notes.entries) {
      if (note.id != id) continue;
      controller.activate(window);
      return true;
    }
    final note = await noteStore?.open(id);
    if (note == null) return false;
    if (_openNotes(_ThisNote(note)) == null) unawaited(note.close());
    return true;
  }

  /// Text opens in Notes, another file where [openFile] says.
  Future<bool> _openFile(FileRef file) async {
    final text = switch (file.entry.kind) {
      FileKind.text || FileKind.code => true,
      _ => false,
    };
    if (text) {
      if (file.source.pathOf(file.id) case final path?) {
        if (await openNote(path)) return true;
      }
    }
    return await openFile?.call(file) ?? false;
  }

  /// Notes comes first for text, and last for a file that may be text.
  List<FileProgram> _programs(FileRef file) {
    final others = filePrograms?.call(file) ?? const [];
    final path = file.source.pathOf(file.id);
    final kind = file.entry.kind;
    final text = kind == FileKind.text || kind == FileKind.code;
    if (noteStore == null ||
        path == null ||
        !(text || kind == FileKind.other)) {
      return others;
    }
    final l10n = otterDesktopL10n();
    final notes = FileProgram(
      label: l10n.appNotes,
      open: () async =>
          await openNote(path) ? null : otterDesktopL10n().notesNotText,
    );
    return text ? [notes, ...others] : [...others, notes];
  }

  /// Writes what was typed and isn't written yet, as when Otter may end.
  Future<void> flushNotes() =>
      Future.wait([for (final note in _notes.values) note.flush()]);

  Future<WindowSurface> _launchNote(WindowId window, _Draft draft) async {
    final store = noteStore;
    if (draft case _LastFile(:final path)) {
      final file = await store?.open(path);
      draft = file == null ? const _LastNote(always: true) : _ThisNote(file);
    }
    final (note, text) = switch (draft) {
      _LastFile() => throw StateError('opened above'),
      _NewNote(:final text) => (store?.create(), text),
      _ThisNote(:final note) => (note, note.text),
      _LastNote(:final always, :final otherwise) => switch (await _lastNote(
        always: always,
      )) {
        final note? => (note, note.text),
        null => (store?.create(), otherwise),
      },
    };
    void another() => _openNotes(const _NewNote(''));
    if (note == null) {
      return WindowSurface(
        DesktopTextEditor(initialText: text, onNew: another),
      );
    }
    _notes[window] = note;
    _opening.remove(note.id);
    return WindowSurface(
      NoteEditor(
        note: note,
        text: text,
        store: store!,
        onNew: another,
        onOpen: (id) => unawaited(openNote(id)),
      ),
      onCloseRequest: () {
        unawaited(_closeNote(window, note));
        return false;
      },
      onDispose: () {
        _notes.remove(window);
        unawaited(note.close());
      },
    );
  }

  /// The last note that isn't open: for the first window of Notes, or for
  /// each one with [always].
  Future<KeptNote?> _lastNote({required bool always}) async {
    final store = noteStore;
    if (store == null) return null;
    final open = {..._opening, for (final note in _notes.values) ?note.id};
    if (!always && (_notes.isNotEmpty || _opening.isNotEmpty)) return null;
    for (final NoteInfo(:id) in store.recent()) {
      if (open.contains(id)) continue;
      // Taken till its window has it.
      _opening.add(id);
      if (await store.open(id) case final note?) return note;
      _opening.remove(id);
    }
    return null;
  }

  /// The windows whose note can't be written, which the person knows.
  final _unwritten = <WindowId>{};

  /// Closes [window] once its [note] is written. If that fails, the window
  /// stays and says so, and closes the next time.
  Future<void> _closeNote(WindowId window, KeptNote note) async {
    if (await note.flush() || !_unwritten.add(window)) {
      _unwritten.remove(window);
      controller.close(window);
      return;
    }
    // Once it's written after all, the next failure is news again.
    void written() {
      if (!note.kept.value) return;
      note.kept.removeListener(written);
      _unwritten.remove(window);
    }

    note.kept.addListener(written);
    final l10n = otterDesktopL10n();
    notifications.post(
      DesktopNotification(
        id: noteNotice,
        app: notes,
        time: _clock(),
        lines: [(title: l10n.notesNotSavedTitle, body: l10n.notesNotSavedBody)],
      ),
    );
  }

  /// Opens Settings, on the page with the id [page] if given.
  void openSettings([String? page]) {
    if (page != null) settingsRoute.show(page);
    controller.open(settings);
  }

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    switch (app) {
      case notes:
        if (_lastFiles case [final file, ...final others]) {
          _lastFiles = others;
          if (file != null) return _launchNote(window, _LastFile(file));
        }
        return _launchNote(window, _next);
      case files:
        return WindowSurface(
          DesktopFileBrowser(
            workspace: fileWorkspace,
            session: _browser = _lastBrowser ?? FileBrowserSession(),
            route: filesRoute,
            onOpenFile: _openFile,
            programs: _programs,
            onShare: shareFiles,
            // A file that Notes can write needs no copy.
            onEditCopy: noteStore == null ? _editCopy : null,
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
            allowClipboard: keepsClipboard,
            allowScreenshots: keepsScreenshots,
            sections: settingsSections,
            route: settingsRoute,
          ),
          islands: true,
        );
      case terminal when runtime != null:
        final session = TerminalViewModel(
          runtime!,
          onEnded: (code) => onShellEnded?.call(code),
        );
        _terminals.add(session);
        final title = ValueNotifier('');
        final surface = WindowSurface(
          TerminalPage(model: session, title: title),
          titled: true,
          onDispose: () {
            _terminals.remove(session);
            session.dispose();
          },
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

  final _terminals = <TerminalViewModel>{};

  /// Whether a command runs in a Terminal, rather than just its prompt.
  bool get runsCommands => _terminals.any((session) => session.busy);

  void dispose() {
    storage.removeListener(_reportStorage);
    notifications.dispose();
    filesRoute.dispose();
    settingsRoute.dispose();
    status?.dispose();
    controller.dispose();
    preferences.removeListener(_savePreferences);
    preferences.dispose();
    fileWorkspace.removeListener(_saveFiles);
    fileWorkspace.dispose();
    storage.dispose();
  }
}

/// What a window of Notes starts with.
sealed class _Draft {
  const _Draft();
}

/// A note with [text] in it, such as a copy of a file. It has a file of its
/// own once the person changes something.
class _NewNote extends _Draft {
  const _NewNote(this.text);

  final String text;
}

/// A note that is open already.
class _ThisNote extends _Draft {
  const _ThisNote(this.note);

  final KeptNote note;
}

/// The file at [path], which the window had the last time, or else a note.
class _LastFile extends _Draft {
  const _LastFile(this.path);

  final String path;
}

/// The note the person had last, or [otherwise] without one. A second
/// window gets an empty one, unless [always].
class _LastNote extends _Draft {
  const _LastNote({this.always = false, this.otherwise = ''});

  final bool always;
  final String otherwise;
}
