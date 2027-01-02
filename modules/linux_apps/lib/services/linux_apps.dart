import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart' show FileProgram;
import 'package:fluffy_desktop_core/fluffy_desktop_core.dart';
import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_linux_apps/l10n/l10n.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/services/desktop_entries.dart';
import 'package:otter_linux_apps/services/linux_chromium.dart';
import 'package:otter_linux_apps/services/linux_programs.dart';
import 'package:otter_linux_apps/ui/program_start_view.dart';
import 'package:otter_programs/otter_programs.dart';

/// Linux programs as Otter apps: the ones Debian lists, to start from the
/// launcher, and each program's windows as Otter windows.
///
/// When a program opens a window, an Otter window opens for it; when the
/// program closes it, the Otter window closes; closing the Otter window
/// asks the program to close. A listed program's windows share its app,
/// so the dock shows them under its icon. Starting a program opens its
/// Otter window at once, and the program's first window fills it.
class LinuxApps implements ApplicationProvider {
  LinuxApps(this.compositor, {this.programs}) {
    compositor
      ..addListener(_sync)
      ..nextFrame = (callback) =>
          SchedulerBinding.instance.scheduleFrameCallback((_) => callback());
    programs?.addListener(_programsChanged);
  }

  /// The windows programs have open.
  final LinuxCompositor compositor;

  /// The programs to list and start, when Debian is there.
  final LinuxPrograms? programs;

  DesktopController? _controller;

  /// Each program window and the Otter window showing it.
  final _shown = <LinuxWindow, ({AppId app, WindowId window})>{};

  /// An app each for windows of programs that aren't listed.
  final _loose = <LinuxWindow, Application>{};
  int _next = 0;

  /// The listed programs' apps, by entry id.
  var _programApps = <String, Application>{};

  /// App ids a started program's windows turned out to give, for programs
  /// whose windows don't say which program they are.
  final _aliases = <String, String>{};

  /// Otter windows waiting for the program started in them.
  final _starting = <_Start>[];

  /// What a started program showed first, by its window, when that window
  /// didn't say whose it is: maybe a splash picture, with the real one to
  /// come.
  final _first = <LinuxWindow, _Start>{};

  /// Started programs that still run and whose first window went away.
  final _between = <_Start>[];

  /// The program window an Otter window is opening for, while it opens.
  LinuxWindow? _arriving;

  /// What the program an Otter window is opening for starts with, while it
  /// opens: a path in Linux.
  String? _file;

  /// Windows the person asked to close, until their program answers: a
  /// second close quits the program.
  final _closing = <LinuxWindow, Timer>{};

  /// How long a program has to close before its window says it hasn't.
  static const patience = Duration(seconds: 2);

  /// How long a started program that ended has to open a window: a
  /// launcher script may end before the program it starts shows.
  static const grace = Duration(seconds: 3);

  /// How long a program that handed over to the one already open has to
  /// open another window, before the one that's there comes forward.
  static const handover = Duration(seconds: 1);

  /// The app id of the listed program [entry].
  static AppId programId(DesktopEntry entry) => AppId('linux:${entry.id}');

  List<DesktopEntry> get _entries => programs?.entries ?? const [];

  /// Opens and closes Otter windows through [controller] from now on.
  void attach(DesktopController controller) {
    _controller?.removeListener(_screenChanged);
    _controller = controller..addListener(_screenChanged);
    _screenChanged();
    _sync();
  }

  /// Programs are told the desktop's size is their screen's.
  void _screenChanged() {
    final area = _controller?.fullWorkArea;
    if (area == null) return;
    compositor.screen = (width: area.width, height: area.height);
  }

  void _programsChanged() => _programApps = {};

  Application _program(DesktopEntry entry) => _programApps.putIfAbsent(
    entry.id,
    () => Application(
      programId(entry),
      entry.name,
      multiple: true,
      pinnedByDefault: false,
      restorable: false,
      listed: entry.listed,
      source: 'Linux',
      titleOf: () => entry.nameIn(FluffyL10n.current),
      keywordsOf: () => entry.keywordsIn(FluffyL10n.current),
    ),
  );

  /// The picture of the program behind [app], when it has one.
  String? iconOf(AppId app) {
    for (final entry in _entries) {
      if (programId(entry) == app) return entry.icon;
    }
    return null;
  }

  /// The app of the program that calls itself [name], or whose desktop
  /// entry is [entry]; null for one that isn't listed.
  AppId? appNamed({String? entry, required String name}) {
    bool same(String? a, String b) => a?.toLowerCase() == b.toLowerCase();
    final found =
        (entry == null
            ? null
            : _entries
                  .where((e) => same(e.id, entry) || same(e.windowClass, entry))
                  .firstOrNull) ??
        _entries
            .where(
              (e) =>
                  same(e.id, name) ||
                  same(e.name, name) ||
                  same(e.windowClass, name),
            )
            .firstOrNull;
    return found == null ? null : programId(found);
  }

  @override
  Iterable<Application> get applications => [
    for (final entry in _entries) _program(entry),
    ..._loose.values,
  ];

  /// The listed program [window] belongs to, by what it calls itself or by
  /// what was learned from one that started.
  DesktopEntry? _entryFor(LinuxWindow window) {
    if (_named(window) case final entry?) return entry;
    final alias = _aliases[window.appId];
    return _entries.where((e) => e.id == alias).firstOrNull;
  }

  /// The listed program [window] names itself.
  DesktopEntry? _named(LinuxWindow window) {
    for (final entry in _entries) {
      if (entry.owns(window.appId)) return entry;
    }
    // Some programs name their windows after themselves rather than their
    // entry, as zenity does for org.gnome.Zenity.
    final appId = window.appId.toLowerCase();
    if (appId.isEmpty) return null;
    for (final entry in _entries) {
      if (entry.program.toLowerCase() == appId) return entry;
    }
    return null;
  }

  /// The programs that open the file at [path] on the device, for Files'
  /// **Open with**.
  List<FileProgram> programsFor(String path) => [
    for (final entry
        in programs?.opening(path.split('/').last) ?? const <DesktopEntry>[])
      FileProgram(
        label: entry.nameIn(FluffyL10n.current),
        open: () async =>
            _open(entry, path) ? null : linuxAppsL10n().filesNotShared,
      ),
  ];

  /// Opens the file at [path] with [entry]'s program. False when Debian
  /// can't reach it.
  bool _open(DesktopEntry entry, String path) {
    final file = compositor.pathFor?.call(path);
    if (file == null) return false;
    _file = file;
    _controller?.open(programId(entry));
    _file = null;
    return true;
  }

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    final arriving = _arriving;
    _arriving = null;
    if (arriving != null) {
      _shown[arriving] = (app: app, window: window);
      return _surface(ProgramSlot(() => _titleOf(arriving), window: arriving));
    }
    for (final entry in _entries) {
      if (programId(entry) == app) return _start(entry, app, window);
    }
    throw UnsupportedError('No Linux program for $app');
  }

  /// Starts [entry]'s program, in an Otter window that waits for it.
  WindowSurface _start(DesktopEntry entry, AppId app, WindowId window) {
    final slot = ProgramSlot<LinuxWindow>(
      () => entry.nameIn(FluffyL10n.current),
    );
    final start = _Start(entry, app, window, slot);
    _starting.add(start);
    void ended(int code) {
      start.running = false;
      _between.remove(start);
      if (!_starting.contains(start)) return;
      if (code == LinuxChromium.refused) {
        slot
          ..refused = true
          ..ended = true;
        return;
      }
      // Many programs run once: the second finds the first, and ends.
      if (code == 0 && _besides(window, app) != null) {
        start.late = Timer(handover, () {
          final open = _besides(window, app);
          if (open == null) {
            slot.ended = true;
          } else {
            _controller!
              ..close(window)
              ..activate(open);
          }
        });
        return;
      }
      // It may have handed over to the program it starts.
      start.late = Timer(grace, () => slot.ended = true);
    }

    final file = _file;
    _file = null;
    final command = file == null ? entry.command : entry.commandFor(file);
    unawaited(programs!.start(command).then(ended, onError: (_) => ended(1)));
    return _surface(slot, start: start);
  }

  /// The window of [app]'s program in front, other than [window].
  WindowId? _besides(WindowId window, AppId app) => _controller?.windows
      .where((w) => w.app.id == app && w.id != window)
      .where((w) => _shown.values.any((shown) => shown.window == w.id))
      .lastOrNull
      ?.id;

  /// What [window] says it has open, or else its program's name. A dialog
  /// without a title says what its toolkit makes up, the name of a file such
  /// as `soffice`.
  String _titleOf(LinuxWindow window) {
    final LinuxWindow(:title, :appId) = window;
    if (title.isEmpty || title.toLowerCase() == appId.toLowerCase()) {
      final app = _shown[window]?.app;
      for (final entry in _entries) {
        if (programId(entry) == app) return entry.nameIn(FluffyL10n.current);
      }
    }
    return _titleFrom(window);
  }

  String _titleFrom(LinuxWindow window) =>
      switch ((window.title, window.appId)) {
        (final title, _) when title.isNotEmpty => title,
        (_, final id) when id.isNotEmpty => id,
        _ => 'Linux',
      };

  WindowSurface _surface(ProgramSlot<LinuxWindow> slot, {_Start? start}) {
    Size? size;
    var focused = false, visible = true;
    var placement = Placement.floating;
    late final WindowSurface surface;
    var onTop = false;
    var calls = '';

    /// Whether the program was told how large its window is. One whose
    /// window nobody sized yet chooses itself, with its first picture.
    var told = false;
    void tellSize(LinuxWindow window, {bool changed = false}) {
      if (told && !changed) return;
      final id = _shown[window]?.window;
      if (!told &&
          id != null &&
          window.fixedSize == null &&
          (_controller?.unsized(id) ?? false)) {
        final drawn = window.drawnSize;
        if (drawn == null) return;
        told = true;
        surface.openingSize.value = Size(drawn.width, drawn.height);
        window.resize(drawn.width.round(), drawn.height.round());
        return;
      }
      if (size case final size?) {
        told = true;
        window.resize(size.width.floor(), size.height.floor());
      }
    }

    void showTitle() {
      if (slot.window case final window?) {
        tellSize(window);
        if (window.appId != calls) {
          _renamed(window, from: calls);
          calls = window.appId;
        }
        // Only when the program changes its mind: the person may have
        // turned it on or off in the window's menu since.
        if (window.staysOnTop != onTop) {
          onTop = window.staysOnTop;
          _keepOnTop(window, on: onTop);
        }
        surface
          ..title.value = _titleOf(window)
          ..frameless.value = window.frameless
          ..fixedSize.value = switch (window.fixedSize) {
            (:final width, :final height) => Size(
              width.toDouble(),
              height.toDouble(),
            ),
            null => null,
          }
          ..minimumSize.value = Size(
            window.minSize.width.toDouble(),
            window.minSize.height.toDouble(),
          );
      }
    }

    // A program that draws its own title bar moves and sizes its window
    // from it.
    void ask(LinuxWindowRequest request) {
      if (request is LinuxWindowActivate) {
        // One without a frame on the screen comes forward too.
        if (_shown[slot.window] case (:final window, app: _)) {
          _controller?.activate(window);
        }
        return;
      }
      final actions = surface.actions;
      if (request case LinuxWindowGrow(:final width, :final height)) {
        // A new size asks the program by itself.
        if (!(actions?.grow(Size(width, height)) ?? false)) {
          slot.window?.askAgain();
        }
        return;
      }
      if (actions == null) return;
      switch (request) {
        case LinuxWindowMove():
          actions.beginMove();
        case LinuxWindowResize(:final horizontal, :final vertical):
          actions.beginResize(horizontal, vertical);
        case LinuxWindowMaximize(:final maximized):
          actions.maximize(maximized: maximized);
        case LinuxWindowMinimize():
          actions.minimize();
        case LinuxWindowMenu():
          actions.showMenu();
        case LinuxWindowActivate() || LinuxWindowGrow():
          break;
      }
    }

    // An X window sits on the X screen where its Otter window is, so the
    // menus its program places on the screen open beside it.
    DesktopWindow? placed;
    void moved() {
      final bounds = placed?.bounds;
      if (bounds == null) return;
      slot.window?.moveTo(bounds.x.round(), bounds.y.round());
    }

    void unplace() {
      placed?.removeListener(moved);
      placed = null;
    }

    LinuxWindow? followed;
    void follow() {
      final window = slot.window;
      if (window == followed) return;
      followed
        ?..removeListener(showTitle)
        ..onRequest = null;
      followed = window?..addListener(showTitle);
      calls = window?.appId ?? '';
      unplace();
      if (window != null && window.isX) {
        if (_shown[window] case (:final window, app: _)) {
          placed = _controller?.getWindow(window)?..addListener(moved);
          moved();
        }
      }
      if (window != null) {
        window
          ..onRequest = ask
          ..visible = visible
          ..activated = focused;
        _place(window, placement);
        told = false;
        tellSize(window);
      }
      if (window == null) {
        surface
          ..frameless.value = false
          ..fixedSize.value = null
          ..minimumSize.value = Size.zero;
      }
      showTitle();
    }

    surface = WindowSurface(
      ProgramStartView(slot: slot),
      titled: true,
      onSize: (value, ratio) {
        size = value;
        // Programs draw for the screen's pixels, so their text is sharp.
        compositor.pixelRatio = ratio;
        // The desktop resizes its windows when its own size changes, which
        // it doesn't announce.
        _screenChanged();
        if (slot.window case final window?) tellSize(window, changed: true);
      },
      onVisibility: (value) {
        visible = value;
        slot.window?.visible = value;
      },
      onFocus: (value) {
        focused = value;
        slot.window?.activated = value;
        if (value) {
          if (slot.window case final window?) _raiseDialog(window);
        }
      },
      onPlacement: (value) {
        placement = value;
        if (slot.window case final window?) _place(window, value);
      },
      // The program decides: it may ask about unsaved work, or refuse.
      // Its window closes when it closes its toplevel. Asked again, Otter
      // quits it.
      onCloseRequest: () {
        final linux = slot.window;
        if (linux == null) return true;
        if (_closing.containsKey(linux)) {
          linux.forceQuit();
        } else {
          linux.close();
          _closing[linux] = Timer(patience, () {
            if (!linux.closed) linux.stuck = true;
          });
        }
        return linux.closed;
      },
      onDispose: () {
        if (start != null) {
          start.late?.cancel();
          _starting.remove(start);
        }
        followed
          ?..removeListener(showTitle)
          ..onRequest = null;
        unplace();
        slot
          ..removeListener(follow)
          ..window?.close()
          ..dispose();
      },
    );
    slot.addListener(follow);
    follow();
    return surface;
  }

  /// Brings forward the dialog that blocks [window], if one does: the
  /// program ignores the window until the dialog is answered.
  void _raiseDialog(LinuxWindow window) {
    WindowId? dialog;
    for (final other in compositor.windows) {
      if (other.parent == window && other.modal) {
        dialog = _shown[other]?.window ?? dialog;
      }
    }
    if (dialog == null) return;
    // Not while the desktop is telling windows about focus.
    final id = dialog;
    scheduleMicrotask(() => _controller?.activate(id));
  }

  void _keepOnTop(LinuxWindow linux, {required bool on}) {
    // Not while the desktop opens the window.
    scheduleMicrotask(() {
      if (_shown[linux] case (:final window, app: _)) {
        _controller?.keepOnTop(window, on: on);
        if (on && linux.poppedOut) _controller?.tuck(window);
      }
    });
  }

  /// [window] calls itself something else now. LibreOffice opens each as
  /// `soffice` and says a moment later whether it's Writer's or Calc's: it
  /// goes to that program, and its dialogs along with it. What calls itself
  /// [from] later is taken to be that program's, until it says otherwise.
  void _renamed(LinuxWindow window, {required String from}) {
    // Not while the desktop opens the window.
    scheduleMicrotask(() {
      final controller = _controller, entry = _named(window);
      if (controller == null || entry == null) return;
      // A dialog is its owner's, whatever it calls itself.
      if (_shown.containsKey(window.parent)) return;
      final app = _program(entry).id;
      if (from.isNotEmpty) _aliases[from] = entry.id;
      if (_shown[window]?.app == app) return;
      _give(window, app);
      // The window opened by itself while another waited for it.
      for (final start
          in _starting.where((s) => s.entry.id == entry.id).toList()) {
        controller.close(start.window);
      }
    });
  }

  void _give(LinuxWindow window, AppId app) {
    final shown = _shown[window];
    if (shown == null) return;
    _shown[window] = (app: app, window: shown.window);
    _loose.remove(window);
    _controller?.giveTo(shown.window, app);
    _controller?.getWindow(shown.window)?.surface?.title.value = _titleOf(
      window,
    );
    for (final dialog in _shown.keys.where((w) => w.parent == window)) {
      if (_shown[dialog]?.app != app) _give(dialog, app);
    }
  }

  /// Tells [window]'s program how Otter placed it.
  static void _place(LinuxWindow window, Placement placement) {
    // Snapped to a side or corner, the window meets the work area's edges.
    final snapped =
        placement != Placement.floating && placement != Placement.maximized;
    window.place(
      maximized: placement == Placement.maximized,
      left: snapped && placement.isLeft,
      right: snapped && !placement.isLeft,
      top: snapped && !placement.isLower,
      bottom: snapped && !placement.isUpper,
    );
  }

  void _sync() {
    final controller = _controller;
    if (controller == null) return;
    final open = compositor.windows.toSet();
    for (final gone in _shown.keys.where((w) => !open.contains(w)).toList()) {
      _closing.remove(gone)?.cancel();
      _loose.remove(gone);
      if (_first.remove(gone) case final start? when start.running) {
        _between.add(start);
      }
      controller.close(_shown.remove(gone)!.window);
    }
    for (final window in open.where((w) => !_shown.containsKey(w))) {
      // A program that opens a window, such as one asking about unsaved
      // work, is answering: closing again asks again.
      for (final asked in _closing.keys.toList()) {
        if (asked.client == window.client) {
          _closing.remove(asked)!.cancel();
          asked.stuck = false;
        }
      }
      final entry = _entryFor(window);
      // A dialog opens over the window it belongs to.
      final owner = _shown[window.parent];
      // A program started from the launcher fills the window waiting for
      // it; a window that names no listed program is taken to be the one
      // started first.
      final start = owner != null
          ? null
          : _starting
                .where((s) => entry == null || s.entry.id == entry.id)
                .firstOrNull;
      if (start != null) {
        _starting.remove(start);
        start.late?.cancel();
        if (entry == null) _learn(window, start);
        _shown[window] = (app: start.app, window: start.window);
        start.slot
          ..ended = false
          ..window = window;
        continue;
      }
      final AppId app;
      if (owner != null && !_loose.values.any((a) => a.id == owner.app)) {
        app = owner.app;
      } else if (entry != null) {
        app = _program(entry).id;
      } else if (owner == null && _between.isNotEmpty) {
        final start = _between.removeLast();
        _learn(window, start);
        app = start.app;
      } else {
        final loose = Application(
          AppId('linux-${_next++}'),
          'Linux',
          pinnedByDefault: false,
          restorable: false,
          listed: false,
          titleOf: () => _titleOf(window),
        );
        _loose[window] = loose;
        app = loose.id;
      }
      _arriving = window;
      final opened = controller.open(app);
      _arriving = null;
      if (opened != null && owner != null) {
        controller
          ..belong(opened, to: owner.window)
          ..centreOver(opened, owner.window);
      }
    }
  }

  /// [window] doesn't say whose it is, and came from [start].
  void _learn(LinuxWindow window, _Start start) {
    _first[window] = start;
    if (window.appId.isNotEmpty) _aliases[window.appId] = start.entry.id;
  }

  /// Stops following the compositor.
  void dispose() {
    compositor.removeListener(_sync);
    _controller?.removeListener(_screenChanged);
    programs?.removeListener(_programsChanged);
    for (final timer in _closing.values) {
      timer.cancel();
    }
    _closing.clear();
    for (final start in _starting) {
      start.late?.cancel();
    }
  }
}

/// An Otter window waiting for the program started in it.
class _Start {
  _Start(this.entry, this.app, this.window, this.slot);

  final DesktopEntry entry;
  final AppId app;
  final WindowId window;
  final ProgramSlot<LinuxWindow> slot;

  /// Whether the program started is still there.
  bool running = true;

  /// Says the program ended without a window, a while after it ended.
  Timer? late;
}
