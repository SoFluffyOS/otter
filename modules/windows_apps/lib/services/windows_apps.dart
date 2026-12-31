import 'dart:async';

import 'package:fluffy_desktop_core/fluffy_desktop_core.dart';
import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:otter_windows_apps/l10n/l10n.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/program_list.dart';
import 'package:otter_windows_apps/services/windows_session.dart';
import 'package:otter_windows_apps/services/windows_window.dart';
import 'package:otter_windows_apps/ui/windows_start_view.dart';

/// Windows programs as Otter apps: the ones Windows has, to start from the
/// launcher, and each of their windows as an Otter window.
///
/// Starting a program opens its Otter window at once, and the program's
/// first window fills it. Any other window gets an Otter window of its
/// own. Closing the Otter window asks the program to close.
class WindowsApps implements ApplicationProvider {
  WindowsApps(this.session, {required this.installed}) {
    session.addListener(_sync);
    session.programs?.addListener(_programsChanged);
  }

  final WindowsSession session;

  /// Whether Windows is there to run programs.
  final ValueGetter<bool> installed;

  DesktopController? _controller;

  /// Each program window and the Otter window showing it.
  final _shown =
      <
        WindowsWindow,
        ({AppId app, WindowId window, ProgramSlot<WindowsWindow> slot})
      >{};

  /// Otter windows waiting for the program started in them, oldest first.
  final _starting = <_Start>[];

  /// Windows nobody waits for by name, till it's clear nobody does.
  final _unclaimed = <WindowsWindow, Timer>{};

  /// The program window an Otter window is opening for, while it opens.
  WindowsWindow? _arriving;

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
      WindowsIcon? icon,
    }) => listed[id] = _Listed(
      Application(
        id,
        name(),
        multiple: true,
        pinnedByDefault: false,
        restorable: false,
        titleOf: name,
      ),
      command: command,
      file: file,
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

  /// Whether [window] is of a program in the launcher. It then belongs to
  /// that one, whatever else is still starting.
  bool _isListed(WindowsWindow window) =>
      _programs.values.any((listed) => listed.file == window.file);

  /// The app a [window] nobody started from the launcher belongs to.
  AppId _appFor(WindowsWindow window) {
    for (final MapEntry(:key, :value) in _programs.entries) {
      if (value.file == window.file) return key;
    }
    return _loose
        .putIfAbsent(
          window.file,
          () => Application(
            AppId('$_prefix?${window.file}'),
            window.file,
            multiple: true,
            pinnedByDefault: false,
            restorable: false,
            listed: false,
          ),
        )
        .id;
  }

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    final arriving = _arriving;
    _arriving = null;
    if (arriving != null) {
      final slot = ProgramSlot(() => _titleOf(arriving), window: arriving);
      _shown[arriving] = (app: app, window: window, slot: slot);
      return _surface(slot);
    }
    final listed = _programs[app];
    if (listed == null || !installed()) {
      throw UnsupportedError('No Windows program for $app');
    }
    final slot = ProgramSlot<WindowsWindow>(() => listed.app.title);
    final start = _Start(listed, app, window, slot);
    _starting.add(start);
    return _surface(slot, start: start);
  }

  Future<void> _run(_Start start) async {
    if (!_starting.contains(start)) return;
    final first = session.state != WindowsState.running;
    start
      ..held = true
      ..late = Timer(
        first ? firstPatience : patience,
        () => start.slot.ended = true,
      );
    try {
      await session.open(start.listed.command);
    } on Exception {
      if (_starting.contains(start)) start.fail();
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

  WindowSurface _surface(ProgramSlot<WindowsWindow> slot, {_Start? start}) {
    (int, int)? size;
    var visible = true, focused = false, maximized = false;
    var ratio = 1.0;
    late final WindowSurface surface;
    WindowsWindow? followed;

    var minimized = false;
    void changed() {
      final window = followed;
      if (window == null) return;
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
      if (size case (final width, final height)) window.resize(width, height);
      if (focused) window.active = true;
      changed();
    }

    surface = WindowSurface(
      WindowsStartView(slot: slot, session: session),
      onSize: (value, pixels) {
        ratio = pixels;
        final now = size = (
          (value.width * ratio).round(),
          (value.height * ratio).round(),
        );
        final area = _controller?.workArea;
        session.screen(
          ((area?.width ?? value.width) * ratio).round(),
          ((area?.height ?? value.height) * ratio).round(),
          ratio,
        );
        slot.window?.resize(now.$1, now.$2);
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
        if (start != null) _settle(start);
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
      final start = _starting
          .where((s) => s.listed.file == window.file)
          .firstOrNull;
      if (start != null) {
        _give(start, window);
      } else if (_starting.isEmpty || _isListed(window)) {
        _openFor(window);
      } else {
        _unclaimed[window] = Timer(claim, () {
          _unclaimed.remove(window);
          if (_starting.firstOrNull case final start?) {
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

  void _give(_Start start, WindowsWindow window) {
    _settle(start);
    _shown[window] = (app: start.app, window: start.window, slot: start.slot);
    start.slot
      ..ended = false
      ..window = window;
  }

  void _openFor(WindowsWindow window) {
    _arriving = window;
    _controller?.open(_appFor(window));
    _arriving = null;
  }

  /// Stops following Windows.
  void dispose() {
    session.removeListener(_sync);
    session.programs?.removeListener(_programsChanged);
    for (final timer in _unclaimed.values) {
      timer.cancel();
    }
    _unclaimed.clear();
    for (final start in _starting) {
      start.late?.cancel();
    }
    _starting.clear();
  }
}

/// A program in the launcher.
class _Listed {
  _Listed(this.app, {required this.command, required this.file, this.icon});

  final Application app;

  /// What starts it, with tabs between its parts.
  final String command;

  /// The program whose window shows then.
  final String file;
  final WindowsIcon? icon;
}

/// An Otter window waiting for the program started in it.
class _Start {
  _Start(this.listed, this.app, this.window, this.slot);

  final _Listed listed;
  final AppId app;
  final WindowId window;
  final ProgramSlot<WindowsWindow> slot;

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
