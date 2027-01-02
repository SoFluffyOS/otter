import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/terminal_session.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';
import 'package:xterm2/core.dart';

/// Where a terminal's shell stands.
enum TerminalStatus {
  /// Not started, or on its way.
  starting,
  running,

  /// The shell ended on its own, as after `exit`.
  ended,

  /// The shell couldn't start.
  failed,
}

/// A terminal session: a shell, and the screen it draws on.
class TerminalViewModel extends ChangeNotifier {
  /// A session with [runtime], or with the one a [RuntimeSelection] has
  /// chosen when it starts: switching runtimes later leaves it as it is.
  TerminalViewModel(LinuxRuntime runtime, {int maxLines = 5000, this.onEnded})
    : _selection = runtime is RuntimeSelection ? runtime : null,
      _runtime = runtime is RuntimeSelection ? runtime.selected : runtime,
      terminal = Terminal(
        maxLines: maxLines,
        platform: switch (defaultTargetPlatform) {
          TargetPlatform.android => TerminalTargetPlatform.android,
          TargetPlatform.iOS => TerminalTargetPlatform.ios,
          TargetPlatform.fuchsia => TerminalTargetPlatform.fuchsia,
          TargetPlatform.linux => TerminalTargetPlatform.linux,
          TargetPlatform.macOS => TerminalTargetPlatform.macos,
          TargetPlatform.windows => TerminalTargetPlatform.windows,
        },
      ) {
    terminal
      ..onOutput = _type
      ..onResize = ((columns, rows, _, _) => _resize(columns, rows))
      ..onTitleChange = _setTitle
      ..onCurrentDirectoryChange = ((uri) => _setTitle(_folderName(uri)));
  }

  LinuxRuntime get runtime => _runtime;
  LinuxRuntime _runtime;

  /// Where the runtime comes from, until the first shell.
  RuntimeSelection? _selection;

  /// Hears how the shell ended, unless its window was closed.
  final void Function(int code)? onEnded;

  /// The screen, its history and what is typed into it.
  final Terminal terminal;

  TerminalStatus _status = TerminalStatus.starting;
  TerminalStatus get status => _status;

  /// How the shell ended, once it has.
  int? get exitCode => _exitCode;
  int? _exitCode;

  /// Why the shell couldn't start, in the system's own words.
  String get failure => _failure;
  String _failure = '';

  /// The folder the shell is in, or what the program in front calls
  /// itself; empty until either says so.
  String get title => _title;
  String _title = '';

  /// Whether Ctrl is held for the next key, from the row of keys a phone
  /// gets.
  bool get controlHeld => _controlHeld;
  bool _controlHeld = false;

  /// Whether an on-screen keyboard types whole words, putting letters
  /// together as Vietnamese Telex does. It holds each word back until it's
  /// finished, which programs that react to single keys can't use, so it's
  /// off until the person wants it.
  bool get wholeWords => _wholeWords;
  bool _wholeWords = false;

  TerminalSession? _session;
  StreamSubscription<String>? _reading;
  bool _opening = false;
  bool _disposed = false;

  /// Whether a command runs in the shell, or a program it started.
  bool get busy => _session?.busy ?? false;

  bool get available => runtime.unavailable == null;

  /// Opens the shell, at the size the screen has now. Does nothing while
  /// one runs; after one ended, starts over on a clear screen.
  Future<void> start() async {
    if (_opening || _session != null || _disposed) return;
    // Otter opens the windows it had before it knows whether Debian is there.
    if (_selection case final selection?) {
      if (selection.looking case final looking?) {
        _opening = true;
        await looking.onError((_, _) {});
        _opening = false;
        if (_disposed) return;
      }
      _selection = null;
      _runtime = selection.selected;
      _changed();
    }
    if (!available) return;
    _opening = true;
    if (_status != TerminalStatus.starting) {
      // A full reset: the program before may have left its own modes on.
      terminal.write('\x1bc');
      _status = TerminalStatus.starting;
      _title = '';
      _changed();
    }
    final size = _size;
    final TerminalSession session;
    try {
      session = await runtime.open(size);
    } on TerminalStartException catch (error) {
      _opening = false;
      _failure = error.message;
      _status = TerminalStatus.failed;
      _changed();
      return;
    }
    _opening = false;
    if (_disposed) {
      await session.close();
      return;
    }
    _session = session;
    if (_size != size) session.resize(_size);
    _status = TerminalStatus.running;
    _reading = session.output
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(terminal.write);
    _changed();
    final code = await session.exitCode;
    await session.close();
    if (_disposed) return;
    _reading = null;
    _session = null;
    _exitCode = code;
    _controlHeld = false;
    _status = TerminalStatus.ended;
    _changed();
    onEnded?.call(code);
  }

  TerminalSize get _size =>
      (columns: terminal.viewWidth, rows: terminal.viewHeight);

  void _resize(int columns, int rows) =>
      _session?.resize((columns: columns, rows: rows));

  /// Holds Ctrl for the next key, or lets it go.
  void toggleControl() {
    _controlHeld = !_controlHeld;
    _changed();
  }

  void toggleWholeWords() {
    _wholeWords = !_wholeWords;
    _changed();
  }

  /// Presses [key], with Ctrl when it is held.
  void press(TerminalKey key) {
    final control = _releaseControl();
    terminal.keyInput(key, ctrl: control);
  }

  void _type(String data) {
    final typed = _controlHeld ? _withControl(data) : data;
    if (typed != null) _releaseControl();
    _session?.write(utf8.encode(typed ?? data));
  }

  bool _releaseControl() {
    final held = _controlHeld;
    if (held) {
      _controlHeld = false;
      _changed();
    }
    return held;
  }

  /// The control character Ctrl makes of [data], or null when it makes
  /// none, as of the terminal's own answers to a program.
  static String? _withControl(String data) {
    if (data.length != 1) return null;
    final code = data.toUpperCase().codeUnitAt(0);
    return code >= 0x40 && code <= 0x5f
        ? String.fromCharCode(code - 0x40)
        : null;
  }

  void _setTitle(String title) {
    if (title == _title) return;
    _title = title;
    _changed();
  }

  /// The last part of a `file://` address, or `/` for the root.
  static String _folderName(String uri) {
    // The path as the shell wrote it: it may hold spaces or a `%`.
    final path = uri.replaceFirst(RegExp('^file://[^/]*'), '');
    return path.split('/').where((part) => part.isNotEmpty).lastOrNull ?? '/';
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_reading?.cancel());
    unawaited(_session?.close());
    terminal.dispose();
    super.dispose();
  }
}
