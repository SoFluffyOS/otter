import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart' show FileProgram;
import 'package:fluffy_desktop_core/fluffy_desktop_core.dart';
import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_windows_apps/l10n/l10n.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/keyboard_room.dart';
import 'package:otter_windows_apps/services/program_list.dart';
import 'package:otter_windows_apps/services/windows_drives.dart';
import 'package:otter_windows_apps/services/windows_runtime.dart';
import 'package:otter_windows_apps/services/windows_session.dart';
import 'package:otter_windows_apps/services/windows_slot.dart';
import 'package:otter_windows_apps/services/windows_window.dart';
import 'package:otter_windows_apps/ui/windows_start_view.dart';

/// Windows programs as Otter apps: the ones Windows has, to start from the
/// launcher, and each of their windows as an Otter window.
///
/// Starting a program opens its Otter window at once, and the program's
/// first window fills it. Any other window gets an Otter window of its
/// own. Closing the Otter window asks the program to close.
class WindowsApps implements ApplicationProvider {
  WindowsApps(
    this.session, {
    required this.installed,
    this.runtime,
    this.drives,
    this.openPage,
  }) {
    session
      ..addListener(_sync)
      ..onMissing = _missed
      ..onOpen = _openOutside;
    session.programs?.addListener(_programsChanged);
  }

  final WindowsSession session;

  /// Whether Windows is there to run programs.
  final ValueGetter<bool> installed;

  /// Installs Microsoft's Visual C++ runtime for the programs that lack it.
  /// Null leaves the offer out.
  final WindowsRuntimeInstall? runtime;

  /// Where Windows has the device's files. Null opens none of them.
  final WindowsDrives? drives;

  /// Opens a web page in the device's browser, for the links in Windows
  /// programs: Windows comes without a browser here.
  final Future<bool> Function(Uri page)? openPage;

  /// Whether the person is in a game that holds the mouse. The pointer has
  /// to stay where it is then, and only its movements count.
  ValueListenable<bool> get mouseHeld => _mouseHeld;
  final _mouseHeld = ValueNotifier(false);

  void _checkMouse() =>
      _mouseHeld.value = session.windows.any((window) => window.holdsMouse);

  DesktopController? _controller;

  /// Each program window and the Otter window showing it.
  final _shown = <WindowsWindow, _Shown>{};

  /// Otter windows waiting for the program started in them, oldest first.
  final _starting = <_Start>[];

  /// Windows nobody waits for by name, till it's clear nobody does.
  final _unclaimed = <WindowsWindow, Timer>{};

  /// The program window an Otter window is opening for, while it opens.
  WindowsWindow? _arriving;

  /// The program an Otter window is opening for to tell that it can't
  /// start, while it opens.
  HostMissing? _failing;

  /// The Otter windows that tell so, by the program's file name.
  final _failed = <String, _Shown>{};

  /// Apps for the windows of programs that aren't listed, by file name.
  final _loose = <String, Application>{};
  Map<AppId, _Listed>? _listed;

  /// How long a window that isn't the started program's waits for that one
  /// to come: some programs, such as the command prompt, show their window
  /// through another program.
  static const claim = Duration(milliseconds: 1500);

  /// How long a program has for its first window before Otter says that
  /// none came, longer when Windows starts first.
  static const patience = Duration(seconds: 20);
  static const firstPatience = Duration(seconds: 60);

  /// The same for a game: Steam may have to start, sign in and update it.
  static const gamePatience = Duration(minutes: 3);

  static const _prefix = 'windows:';

  /// Whether [app] is one of these.
  static bool owns(AppId app) => app.value.startsWith(_prefix);

  /// The app id of the built-in [program].
  static AppId builtIn(BuiltInProgram program) =>
      AppId('$_prefix${program.name}');

  /// Opens and closes Otter windows through [controller] from now on.
  void attach(DesktopController controller) {
    _controller = controller;
    _sync();
  }

  void _programsChanged() => _listed = null;

  Map<AppId, _Listed> get _programs => _listed ??= _list();

  Map<AppId, _Listed> _list() {
    final found = session.programs?.programs ?? const <WindowsProgram>[];
    final listed = <AppId, _Listed>{};
    void add(
      AppId id,
      String Function() name, {
      required String command,
      required String file,
      String? folder,
      String? gameFolder,
      WindowsIcon? icon,
    }) => listed[id] = _Listed(
      Application(
        id,
        name(),
        multiple: true,
        pinnedByDefault: false,
        restorable: false,
        source: 'Windows',
        titleOf: name,
        keywordsOf: () => [if (gameFolder == null) file],
      ),
      command: command,
      file: file,
      folder: folder,
      gameFolder: gameFolder,
      icon: icon,
    );
    for (final program in BuiltInProgram.values) {
      add(
        builtIn(program),
        () => builtInName(program),
        command: program.command,
        file: program.file,
        icon: found.where((p) => p.file == program.file).firstOrNull?.icon,
      );
    }
    final files = {for (final p in BuiltInProgram.values) p.file};
    for (final program in found) {
      if (files.contains(program.file)) continue;
      add(
        AppId('$_prefix${program.path.toLowerCase()}'),
        () => program.name,
        // Windows' shell opens it: a shortcut can have arguments.
        command: shellStart(program.path),
        file: program.file,
        folder: program.folder,
        gameFolder: program.gameFolder,
        icon: program.icon,
      );
    }
    return listed;
  }

  /// The name of the built-in [program] in the language on screen.
  static String builtInName(BuiltInProgram program) {
    final l10n = windowsAppsL10n();
    return switch (program) {
      BuiltInProgram.explorer => l10n.windowsExplorer,
      BuiltInProgram.notepad => l10n.windowsNotepad,
      BuiltInProgram.commandPrompt => l10n.windowsCommandPrompt,
    };
  }

  /// The picture of the program behind [app], when it has one.
  WindowsIcon? iconOf(AppId app) {
    if (_programs[app]?.icon case final icon?) return icon;
    for (final MapEntry(key: window, value: shown) in _shown.entries) {
      if (shown.app == app && window.icon != null) return window.icon;
    }
    return null;
  }

  @override
  Iterable<Application> get applications => [
    if (installed())
      for (final listed in _programs.values) listed.app,
    ..._loose.values,
  ];

  /// Whether the file at [path] is a program or an installer for Windows.
  static bool runs(String path) =>
      _program(path) || path.toLowerCase().endsWith('.msi');

  static bool _program(String path) => path.toLowerCase().endsWith('.exe');

  /// Windows, for the file at [path] on the device in Files' **Open with**.
  List<FileProgram> programsFor(String path) => [
    if (installed() && drives != null)
      FileProgram(
        label: 'Windows',
        open: () async =>
            openFile(path) ? null : windowsAppsL10n().windowsBadName,
      ),
  ];

  /// Opens the file at [path] on the device as a double-click in Windows
  /// does: a program runs, and any other file goes to the one Windows has
  /// for it. False when Windows can't have a file with that name.
  bool openFile(String path) {
    final file = drives?.pathOf(path);
    if (file == null) return false;
    final name = path.split('/').last;
    // Which program a document opens with is Windows' business: the next
    // window is taken for it. Programs have the name in their title, some
    // without its ending.
    final program = _program(path);
    final dot = name.lastIndexOf('.');
    final app = program
        ? _appFor(file, name: name)
        : _looseApp('/$name', dot > 0 ? name.substring(0, dot) : name);
    _file = _Listed(
      Application(app, name),
      command: shellStart(file),
      file: program ? windowsFileName(file) : '',
    );
    _controller?.open(app);
    _file = null;
    return true;
  }

  /// The file an Otter window is opening for, while it opens.
  _Listed? _file;

  void _openOutside(String what) {
    if (Uri.tryParse(what) case final page?
        when page.isScheme('http') || page.isScheme('https')) {
      unawaited(openPage?.call(page));
      return;
    }
    // A file none of Windows' programs opens.
    final name = what.split('/').last;
    for (final start in _starting) {
      if (!start.listed.takesAny || start.listed.app.title != name) continue;
      start.late?.cancel();
      start.slot.unknown = true;
      return;
    }
  }

  /// The program in the launcher that the one at [path] belongs to, if any:
  /// itself, or the one whose folder it is in, as with the program that
  /// shows Steam's windows.
  _Listed? _listedFor(String path) {
    final programs = _programs.values;
    return programs.where((listed) => listed.owns(path)).firstOrNull ??
        _nearest(path, programs);
  }

  /// The one of [programs] with the deepest folder around [path], unless
  /// there are several in it.
  static _Listed? _nearest(String path, Iterable<_Listed> programs) {
    final lower = path.toLowerCase();
    // A game that isn't listed is no part of Steam.
    if (lower.contains(r'\steamapps\common\')) return null;
    _Listed? nearest;
    var several = false;
    for (final listed in programs) {
      final folder = listed.folder;
      if (folder == null || !lower.startsWith(folder)) continue;
      final deepest = nearest?.folder?.length ?? 0;
      if (folder.length < deepest) continue;
      several = folder.length == deepest;
      nearest = listed;
    }
    return several ? null : nearest;
  }

  /// The app that a program nobody started from the launcher belongs to, by
  /// its [path] or just its file name. It's called [name] if it isn't
  /// listed.
  AppId _appFor(String path, {String? name}) {
    if (_listedFor(path) case final listed?) return listed.app.id;
    final file = windowsFileName(path);
    return _looseApp(file, name ?? file);
  }

  /// The app for the windows of the program [file], which isn't listed.
  AppId _looseApp(String file, String name) => _loose
      .putIfAbsent(
        file,
        () => Application(
          AppId('$_prefix?$file'),
          name,
          multiple: true,
          pinnedByDefault: false,
          restorable: false,
          listed: false,
        ),
      )
      .id;

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    final arriving = _arriving;
    _arriving = null;
    if (arriving != null) {
      final slot = WindowsSlot(() => _titleOf(arriving), window: arriving);
      _shown[arriving] = (app: app, window: window, slot: slot);
      return _surface(slot);
    }
    final failing = _failing;
    _failing = null;
    if (failing != null) {
      final file = failing.program.toLowerCase();
      final slot = WindowsSlot(() => failing.program, missing: failing.file);
      final told = _failed[file] = (app: app, window: window, slot: slot);
      return _surface(
        slot,
        onClosed: () {
          if (_failed[file] == told) _failed.remove(file);
          if (!_shown.keys.any((w) => w.file == file)) _loose.remove(file);
        },
      );
    }
    final listed = _file ?? _programs[app];
    _file = null;
    if (listed == null || !installed()) {
      throw UnsupportedError('No Windows program for $app');
    }
    final slot = WindowsSlot(() => listed.app.title);
    final start = _Start(listed, app, window, slot);
    slot.startAgain = () => _again(start);
    _starting.add(start);
    return _surface(slot, start: start);
  }

  Future<void> _run(_Start start) async {
    if (!_starting.contains(start)) return;
    final first = session.state != WindowsState.running;
    start
      ..held = true
      ..late = Timer(
        start.listed.gameFolder != null
            ? gamePatience
            : first
            ? firstPatience
            : patience,
        () => start.slot.ended = true,
      );
    try {
      await session.open(start.listed.command);
    } on Exception {
      if (_starting.contains(start)) start.fail();
    }
  }

  /// Starts the program of [start] once more: it couldn't start before.
  void _again(_Start start) {
    if (!_starting.contains(start)) return;
    start.late?.cancel();
    start.slot
      ..ended = false
      ..missing = null;
    if (!start.held) return;
    session.release();
    unawaited(_run(start));
  }

  /// Installs the runtime with [file] in it, then starts every program that
  /// waited for it.
  Future<void> _installRuntime(String file) async {
    final runtime = this.runtime;
    if (runtime == null) return;
    if (!await runtime.install(runtime.lacking(file))) return;
    final waiting = [
      for (final start in _starting) start.slot,
      for (final told in _failed.values) told.slot,
    ];
    for (final slot in waiting) {
      if (slot.missing case final file? when WindowsRuntime.has(file)) {
        slot.repair();
      }
    }
  }

  /// A program can't start. Windows would say so in a window of its own.
  void _missed(HostMissing missing) {
    final file = missing.program.toLowerCase();
    // It runs all the same: only a part of it lacks something.
    if (session.windows.any((window) => window.file == file)) return;
    final start =
        _starting.where((s) => s.listed.file == file).firstOrNull ??
        // Such as a program that another one starts.
        (_programs.values.any((listed) => listed.file == file)
            ? null
            : _starting.where((s) => s.slot.missing == null).firstOrNull);
    if (start != null) {
      start.late?.cancel();
      // The first file says enough: the others may well come with it.
      start.slot.missing ??= missing.file;
    } else if (!_failed.containsKey(file)) {
      _failing = missing;
      _controller?.open(_appFor(file));
      _failing = null;
    }
  }

  /// [start] has its window, or its Otter window closed.
  void _settle(_Start start) {
    if (!_starting.remove(start)) return;
    start.late?.cancel();
    if (start.held) session.release();
  }

  static String _titleOf(WindowsWindow window) =>
      window.title.isEmpty ? window.file : window.title;

  WindowSurface _surface(
    WindowsSlot slot, {
    _Start? start,
    VoidCallback? onClosed,
  }) {
    final room = KeyboardRoom(
      (width, height) => slot.window?.resize(width, height),
    );
    var visible = true, focused = false, maximized = false;
    var ratio = 1.0;
    late final WindowSurface surface;
    WindowsWindow? followed;

    var minimized = false;
    void changed() {
      final window = followed;
      if (window == null) return;
      _checkMouse();
      surface
        ..title.value = _titleOf(window)
        // Its tabs or menu are in its title bar, so Otter's goes. Windows'
        // own isn't in the picture: Otter's does the same.
        ..frameless.value = window.titleBar == WindowsTitleBar.own
        ..fixedSize.value = switch (window.fixedSize) {
          (final width, final height) => Size(width / ratio, height / ratio),
          null => null,
        };
      // Its own button minimizes the Otter window too.
      if (window.minimized && !minimized) surface.actions?.minimize();
      minimized = window.minimized;
    }

    void ask(WindowsWish wish) {
      final actions = surface.actions;
      if (actions == null) return;
      switch (wish) {
        case WindowsWish.move:
          slot.window?.takePress();
          actions.beginMove();
        case WindowsWish.maximize:
          actions.maximize(maximized: !maximized);
      }
    }

    void follow() {
      final window = slot.window;
      if (window == followed) return;
      followed
        ?..removeListener(changed)
        ..onWish = null;
      followed = window?..addListener(changed);
      if (window == null) {
        surface
          ..title.value = ''
          ..frameless.value = false
          ..fixedSize.value = null;
        return;
      }
      window.onWish = ask;
      window.visible = visible;
      if (room.size case (final width, final height)) {
        window.resize(width, height);
      }
      if (focused) window.active = true;
      changed();
    }

    surface = WindowSurface(
      WindowsStartView(
        slot: slot,
        session: session,
        runtime: runtime,
        onInstall: _installRuntime,
      ),
      titled: true,
      onSize: (value, pixels) {
        ratio = pixels;
        final area = _controller?.fullWorkArea;
        session.screen(
          ((area?.width ?? value.width) * ratio).round(),
          ((area?.height ?? value.height) * ratio).round(),
          ratio,
        );
        room.resize(
          (value.width * ratio).round(),
          (value.height * ratio).round(),
        );
        changed();
        // Windows starts knowing the screen, so the program waits for it.
        if (start != null && !start.held) unawaited(_run(start));
      },
      onVisibility: (value) {
        visible = value;
        slot.window?.visible = value;
      },
      onFocus: (value) {
        focused = value;
        slot.window?.active = value;
        _checkMouse();
      },
      onPlacement: (value) => maximized = value == Placement.maximized,
      // The program decides: it may ask about unsaved work, or refuse. Its
      // Otter window closes when its own does.
      onCloseRequest: () {
        final window = slot.window;
        if (window == null || window.closed) return true;
        window.close();
        return false;
      },
      onDispose: () {
        room.dispose();
        if (start != null) _settle(start);
        onClosed?.call();
        followed
          ?..removeListener(changed)
          ..onWish = null;
        final window = slot.window;
        slot
          ..removeListener(follow)
          ..dispose();
        if (window != null && !window.closed) window.close();
      },
    );
    slot.addListener(follow);
    follow();
    return surface;
  }

  void _sync() {
    final controller = _controller;
    if (controller == null) return;
    final open = session.windows.toSet();
    _checkMouse();
    for (final gone
        in _unclaimed.keys.where((w) => !open.contains(w)).toList()) {
      _unclaimed.remove(gone)!.cancel();
    }
    for (final gone in _shown.keys.where((w) => !open.contains(w)).toList()) {
      final shown = _shown.remove(gone)!;
      if (session.state == WindowsState.off && session.lost) {
        // The person didn't close it, so the Otter window stays and tells
        // what happened.
        shown.slot
          ..ended = true
          ..window = null;
      } else {
        controller.close(shown.window);
      }
      if (!_shown.keys.any((w) => w.file == gone.file)) {
        _loose.remove(gone.file);
      }
    }
    for (final window in open) {
      if (_shown.containsKey(window) || _unclaimed.containsKey(window)) {
        continue;
      }
      final listed = _listedFor(window.program);
      final start = _starting
          .where(
            (s) => s.listed.owns(window.program) || s.app == listed?.app.id,
          )
          .followedBy(_starting.where((s) => s.listed.takesAny))
          .firstOrNull;
      if (start != null) {
        _give(start, window);
      } else if (_failed.remove(window.file) case final told?) {
        // It lacked something the last time, and starts now.
        _shown[window] = told;
        told.slot
          ..missing = null
          ..window = window;
      } else if (_anyStart == null || listed != null) {
        _openFor(window);
      } else {
        _unclaimed[window] = Timer(claim, () {
          _unclaimed.remove(window);
          if (_anyStart case final start?) {
            _give(start, window);
          } else {
            _openFor(window);
          }
        });
      }
    }
    // Windows ended before the program had a window.
    if (session.state == WindowsState.off && session.lost) {
      for (final start in _starting) {
        if (start.held) start.fail();
      }
    }
  }

  /// The oldest start that may show its window through another program. A
  /// game's window is known by its folder, and the others are Steam's.
  _Start? get _anyStart =>
      _starting.where((s) => s.listed.gameFolder == null).firstOrNull;

  void _give(_Start start, WindowsWindow window) {
    _settle(start);
    _shown[window] = (app: start.app, window: start.window, slot: start.slot);
    start.slot
      ..ended = false
      ..missing = null
      ..window = window;
  }

  void _openFor(WindowsWindow window) {
    _arriving = window;
    _controller?.open(_appFor(window.program));
    _arriving = null;
  }

  /// Stops following Windows.
  void dispose() {
    session
      ..removeListener(_sync)
      ..onMissing = null
      ..onOpen = null;
    session.programs?.removeListener(_programsChanged);
    for (final timer in _unclaimed.values) {
      timer.cancel();
    }
    _unclaimed.clear();
    for (final start in _starting) {
      start.late?.cancel();
    }
    _starting.clear();
    _mouseHeld.dispose();
  }
}

/// An Otter window with a Windows program in it.
typedef _Shown = ({AppId app, WindowId window, WindowsSlot slot});

/// A program in the launcher.
class _Listed {
  _Listed(
    this.app, {
    required this.command,
    required this.file,
    this.folder,
    this.gameFolder,
    this.icon,
  });

  final Application app;

  /// What starts it, with tabs between its parts.
  final String command;

  /// The program whose window shows then. Empty for a game, and for a file
  /// that Windows picks the program for.
  final String file;

  /// Whether the next window is taken for it: nobody knows which program
  /// Windows has for a file.
  bool get takesAny => file.isEmpty && gameFolder == null;

  /// The folder with the program and its helpers, in lower case, or null
  /// when others share it.
  final String? folder;

  /// Where the program is, for a game that Steam starts, in lower case.
  final String? gameFolder;
  final WindowsIcon? icon;

  /// Whether the program at [path] is this one.
  bool owns(String path) => switch (gameFolder) {
    final folder? => path.toLowerCase().startsWith(folder),
    null => windowsFileName(path) == file,
  };
}

/// An Otter window waiting for the program started in it.
class _Start {
  _Start(this.listed, this.app, this.window, this.slot);

  final _Listed listed;
  final AppId app;
  final WindowId window;
  final WindowsSlot slot;

  /// Whether Windows stays for it.
  bool held = false;

  /// Says that no window came, a while after the start.
  Timer? late;

  /// No window comes any more: Windows isn't there.
  void fail() {
    late?.cancel();
    slot.ended = true;
  }
}
