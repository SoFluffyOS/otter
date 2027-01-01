import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/program_list.dart';
import 'package:otter_windows_apps/services/windows_engine.dart';
import 'package:otter_windows_apps/services/windows_link.dart';
import 'package:otter_windows_apps/services/windows_window.dart';
import 'package:wayland_server/wayland_server.dart' show Fd;

/// Where Windows stands.
enum WindowsState { off, starting, running }

/// Windows, started for the first program and stopped a while after the
/// last window closed, and the windows its programs have open.
class WindowsSession extends ChangeNotifier {
  WindowsSession(
    this._engine, {
    this.programs,
    this.idle = const Duration(seconds: 30),
  });

  final WindowsEngine _engine;

  /// The list of installed programs, read again when Windows wrote it.
  final WindowsPrograms? programs;

  /// How long Windows runs on without a window or a program that starts.
  final Duration idle;

  WindowsState get state => _state;
  WindowsState _state = WindowsState.off;

  /// The windows, oldest first.
  List<WindowsWindow> get windows => List.unmodifiable(_windows.values);
  final _windows = <int, WindowsWindow>{};

  /// Whether Windows ended by itself the last time, rather than when Otter
  /// or the person ended it.
  bool get lost => _lost;
  bool _lost = false;

  /// Told when a program can't start because Windows lacks a file.
  void Function(HostMissing missing)? onMissing;

  /// Told what Windows wants the device to open.
  void Function(String what)? onOpen;

  /// The Otter windows that wait for a program.
  int _waiting = 0;

  WindowsRun? _run;
  WindowsLink? _link;
  Future<void>? _starting, _stopping;

  /// Tells one run from the next, for answers that come late.
  int _turn = 0;
  Timer? _quiet, _lister, _keeper, _shrinker;
  bool _disposed = false;

  /// The screen Windows is told about, in pixels, and pixels to the point.
  int _width = 1280, _height = 800;
  double _ratio = 1;

  /// Whether the screen is as large as the desktop, whatever is open.
  bool _roomy = false;

  /// Windows' measure of [ratio], within what it takes.
  static int dpiFor(double ratio) => (96 * ratio).round().clamp(96, 480);

  /// Tells Windows how large the desktop is, for its next start, and how
  /// many pixels a point has, from now on.
  void screen(int width, int height, double ratio) {
    _width = width.clamp(200, 8192);
    _height = height.clamp(200, 8192);
    if (dpiFor(ratio) == dpiFor(_ratio)) return;
    _ratio = ratio;
    _tellScreen(dpi: dpiFor(ratio));
  }

  /// Nobody sees Windows' own desktop, so its screen is as large as the
  /// largest window. A program that starts beside a small one would fit
  /// itself into that, so the screen is the desktop's till it has a window.
  void _tellScreen({int dpi = 0}) =>
      _link?.send('z 0 0 $dpi${_roomy ? ' $_width $_height' : ''}');

  /// Runs [command], a program and its arguments with tabs between, and
  /// starts Windows first where it doesn't run. Throws when it can't.
  /// Windows then stays until [release].
  Future<void> open(String command) async {
    _waiting++;
    _rest();
    try {
      await _stopping;
      await (_starting ??= _start());
      _shrinker?.cancel();
      _roomy = true;
      _tellScreen();
      _link?.send('r\t$command');
    } on Object {
      _starting = null;
      rethrow;
    }
  }

  /// The Otter window of an [open] has its window, or waits no more.
  void release() {
    if (_waiting > 0) _waiting--;
    _rest();
    if (_waiting > 0 || !_roomy) return;
    // Not before Windows knows the size of the program's Otter window.
    _shrinker?.cancel();
    _shrinker = Timer(const Duration(seconds: 2), () {
      _roomy = false;
      _tellScreen();
    });
  }

  Future<void> _start() async {
    final turn = ++_turn;
    _lost = false;
    _to(WindowsState.starting);
    final WindowsRun run;
    try {
      run = await _engine.start(
        width: _width,
        height: _height,
        dpi: dpiFor(_ratio),
      );
    } on Object {
      if (turn == _turn) {
        _lost = true;
        _to(WindowsState.off);
      }
      rethrow;
    }
    if (turn != _turn) {
      await run.stop();
      return;
    }
    _run = run;
    unawaited(run.ended.then((_) => _ended(turn)));
    _link =
        WindowsLink(
            run.connect,
            // Nobody sees Windows' own desktop: each window is an Otter
            // window.
            hello: 'z 0 0',
            onMessage: _take,
            onLost: () => _ended(turn),
          )
          ..send('g')
          // Its shell logs on, which programs need. Windows only starts for
          // a program the person opens, so none starts along with it.
          ..send('r\tpntshell.exe\tedge\t0\tdark\talone');
    _to(WindowsState.running);
  }

  void _take(HostMessage message, Fd? memory) {
    memory?.close();
    switch (message) {
      case HostWindow(:final id):
        if (_windows[id] case final window?) {
          window.update(message);
          // Some give their icon only after the window shows.
          if (window.icon == null) _link?.send('o $id');
          return;
        }
        final run = _run;
        if (run == null) return;
        _windows[id] = WindowsWindow(
          id,
          program: message.program,
          title: message.title,
          minimized: message.minimized,
          connect: run.connect,
          session: (line) => _link?.send(line),
          textures: PictureTextures.platform,
        );
        _link?.send('o $id');
        _rest();
        notifyListeners();
      case HostWindowEnded(:final id):
        if (_windows.remove(id) case final window?) {
          _close([window]);
          _mayHaveInstalled(window);
        }
      case HostIcon(:final id, :final icon):
        if (_windows[id] case final window?) {
          window.icon = icon;
          notifyListeners();
        }
      case HostClipboard(:final text):
        unawaited(Clipboard.setData(ClipboardData(text: text)));
      case HostShell():
        _keepFocus();
        _listPrograms();
      case HostMissing():
        onMissing?.call(message);
      case HostOpen(:final what):
        onOpen?.call(what);
      case HostEnded():
        unawaited(stop());
      default:
    }
  }

  void _close(List<WindowsWindow> gone) {
    for (final window in gone) {
      window.markClosed();
    }
    _rest();
    notifyListeners();
  }

  /// Windows' shell takes the keyboard while it starts, a few seconds after
  /// the first program may have opened its window: it goes back there.
  void _keepFocus() {
    void keep() {
      for (final window in _windows.values) {
        window.keepFocus();
      }
    }

    keep();
    _keeper?.cancel();
    _keeper = Timer.periodic(const Duration(seconds: 1), (timer) {
      keep();
      if (timer.tick >= 5) timer.cancel();
    });
  }

  /// Lists the programs again once the [window] of one that isn't in the
  /// list closed: installers are such programs.
  void _mayHaveInstalled(WindowsWindow window) {
    final programs = this.programs;
    // Without a list there is one to come.
    if (programs?.written == null || programs!.has(window.program)) return;
    _listPrograms(after: const Duration(seconds: 2));
  }

  /// Has Windows write down which programs it has, and reads that.
  void _listPrograms({Duration? after}) {
    final programs = this.programs;
    if (programs == null) return;
    // Not while everything else starts, unless there is no list yet.
    after ??= Duration(seconds: programs.written == null ? 1 : 20);
    _lister?.cancel();
    _lister = Timer(after, () {
      _link?.send('r\tpntshell.exe\tprograms');
      var tries = 0;
      _lister = Timer.periodic(const Duration(seconds: 1), (timer) async {
        if (++tries >= 60 || await programs.load()) timer.cancel();
      });
    });
  }

  /// Stops Windows after a while with nothing open.
  void _rest() {
    _quiet?.cancel();
    if (_disposed || _waiting > 0 || _windows.isNotEmpty) return;
    if (_state == WindowsState.off) return;
    _quiet = Timer(idle, () => unawaited(stop()));
  }

  /// Windows ended by itself.
  void _ended(int turn) {
    if (turn != _turn || _disposed) return;
    _lost = true;
    unawaited(stop());
  }

  /// Ends Windows and every program in it. They aren't asked.
  Future<void> stop() => _stopping ??= _stop().whenComplete(() {
    _stopping = null;
  });

  Future<void> _stop() async {
    _turn++;
    _starting = null;
    _quiet?.cancel();
    _lister?.cancel();
    _keeper?.cancel();
    _shrinker?.cancel();
    _roomy = false;
    _link?.close();
    _link = null;
    final run = _run;
    _run = null;
    final gone = windows;
    _windows.clear();
    if (_state != WindowsState.off) {
      _state = WindowsState.off;
      _close(gone);
    }
    await run?.stop();
  }

  void _to(WindowsState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}
