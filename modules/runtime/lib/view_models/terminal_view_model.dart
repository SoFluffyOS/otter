import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';

/// One command typed in the terminal and what it printed.
class TerminalEntry {
  TerminalEntry(this.command, this.folder);

  final String command;

  /// Where it ran.
  final String folder;
  final List<RuntimeLine> lines = [];

  /// How it ended, or null while it runs.
  int? exitCode;

  /// Ended with Stop rather than on its own.
  bool stopped = false;

  /// Lines dropped from the start of a long output.
  int dropped = 0;

  /// Adds [line], or draws it over the last line from the same stream when
  /// that one was [RuntimeLine.partial], as a progress meter redraws. Keeps
  /// at most [limit] lines.
  void add(RuntimeLine line, {required int limit}) {
    for (var i = lines.length - 1; i >= 0; i--) {
      final earlier = lines[i];
      if (earlier.error != line.error) continue;
      if (earlier.partial) {
        lines[i] = line;
        return;
      }
      break;
    }
    lines.add(line);
    if (lines.length > limit) {
      lines.removeAt(0);
      dropped++;
    }
  }
}

/// A terminal session: the folder it is in, the commands typed and their
/// output. Each command runs in a fresh shell; `cd` and `clear` are the
/// terminal's own.
class TerminalViewModel extends ChangeNotifier {
  /// A session with [runtime], or with the one a [RuntimeSelection] has
  /// chosen now: switching runtimes later leaves this session as it is.
  TerminalViewModel(LinuxRuntime runtime, {this.maxLines = 2000})
    : runtime = runtime is RuntimeSelection ? runtime.selected : runtime;

  final LinuxRuntime runtime;

  /// The most output kept for one command.
  final int maxLines;

  final List<TerminalEntry> entries = [];

  /// The folder the next command runs in, once known.
  String? folder;

  RuntimeRun? _running;
  StreamSubscription<RuntimeLine>? _reading;
  final List<String> _history = [];
  int _recall = 0;
  Timer? _batch;
  bool _disposed = false;

  bool get running => _running != null;

  bool get available => runtime.unavailable == null;

  /// Finds where commands start.
  Future<void> start() async {
    if (!available || folder != null) return;
    folder = await runtime.home();
    _changed();
  }

  /// Runs [input], or handles it when it is `cd` or `clear`.
  Future<void> submit(String input) async {
    final command = input.trim();
    if (command.isEmpty || running || !available) return;
    if (_history.lastOrNull != command) _history.add(command);
    _recall = _history.length;
    await start();
    final here = folder!;
    if (command == 'clear' || command == 'cls') {
      clear();
      return;
    }
    final entry = TerminalEntry(command, here);
    entries.add(entry);
    if (_changeFolder(command) case final target?) {
      final next = await runtime.resolveFolder(here, target);
      if (next == null) {
        entry.lines.add((
          text: 'cd: no such folder: $target',
          error: true,
          partial: false,
        ));
        entry.exitCode = 1;
      } else {
        folder = next;
        entry.exitCode = 0;
      }
      _changed();
      return;
    }
    final run = runtime.run(command, folder: here);
    _running = run;
    _changed();
    final read = Completer<void>();
    _reading = run.output.listen((line) {
      entry.add(line, limit: maxLines);
      _soon();
    }, onDone: read.complete);
    final code = await run.exitCode;
    // The last lines may still be on their way.
    await read.future;
    _reading = null;
    entry.exitCode = code;
    _running = null;
    _changed();
  }

  /// The folder `cd` names, '' for home, or null when [command] isn't cd.
  static String? _changeFolder(String command) {
    if (command == 'cd') return '';
    if (!command.startsWith('cd ')) return null;
    final target = command.substring(3).trim();
    // Quotes around a folder with spaces.
    if (target.length > 1 &&
        (target.startsWith('"') && target.endsWith('"') ||
            target.startsWith("'") && target.endsWith("'"))) {
      return target.substring(1, target.length - 1);
    }
    return target;
  }

  /// Ends the command that runs now.
  void stop() {
    final run = _running;
    if (run == null) return;
    entries.lastOrNull?.stopped = true;
    run.stop();
  }

  void clear() {
    if (running) return;
    entries.clear();
    _changed();
  }

  /// The command typed before the one recalled last, or null at the start.
  String? previous() {
    if (_recall == 0) return null;
    _recall--;
    return _history[_recall];
  }

  /// The command typed after the one recalled last; '' past the newest.
  String? next() {
    if (_recall >= _history.length) return null;
    _recall++;
    return _recall == _history.length ? '' : _history[_recall];
  }

  // A command can print thousands of lines at once: redraw at most once a
  // frame.
  void _soon() {
    _batch ??= Timer(const Duration(milliseconds: 16), () {
      _batch = null;
      _changed();
    });
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _batch?.cancel();
    stop();
    unawaited(_reading?.cancel());
    super.dispose();
  }
}
