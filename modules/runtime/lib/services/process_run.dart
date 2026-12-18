import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/terminal_lines.dart';

/// Starts a program, as [Process.start] does.
typedef ProcessStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
});

/// [Process.start], with the environment given added to Otter's own.
Future<Process> startProcess(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
}) => Process.start(
  executable,
  arguments,
  workingDirectory: workingDirectory,
  environment: environment,
);

/// A program started for a command: its output a line at a time, and a way
/// to stop it and everything it started.
class ProcessRun implements RuntimeRun {
  ProcessRun(Future<Process> starting, {required this.windows}) {
    unawaited(_follow(starting));
  }

  final bool windows;
  final _lines = StreamController<RuntimeLine>();
  final _exit = Completer<int>();
  Process? _process;
  bool _stopped = false;
  Timer? _force;

  @override
  Stream<RuntimeLine> get output => _lines.stream;

  @override
  Future<int> get exitCode => _exit.future;

  Future<void> _follow(Future<Process> starting) async {
    final Process process;
    try {
      process = await starting;
    } on ProcessException catch (error) {
      _lines.add((text: error.message, error: true, partial: false));
      // Closing waits for a listener; nobody may be reading.
      unawaited(_lines.close());
      _exit.complete(127);
      return;
    }
    _process = process;
    if (_stopped) stop();
    // Nothing is typed into it: a program that asks for input ends.
    unawaited(process.stdin.close().catchError((_) {}));
    StreamSubscription<TerminalLine> read(
      Stream<List<int>> stream, {
      required bool error,
    }) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const TerminalLines())
        .listen(
          (line) => _lines.add((
            text: line.text,
            error: error,
            partial: line.partial,
          )),
        );
    final readers = [
      read(process.stdout, error: false),
      read(process.stderr, error: true),
    ];
    final ended = [for (final reader in readers) reader.asFuture<void>()];
    final code = await process.exitCode;
    // A program the shell started may outlive it and keep the output open:
    // wait a moment for the last lines, then stop listening.
    await Future.wait(ended)
        .timeout(const Duration(milliseconds: 500), onTimeout: () => const []);
    for (final reader in readers) {
      await reader.cancel();
    }
    // Closing waits for a listener; nobody may be reading.
    unawaited(_lines.close());
    _force?.cancel();
    _exit.complete(code);
  }

  @override
  void stop() {
    _stopped = true;
    final process = _process;
    if (process == null) return;
    // The shell and every program it started.
    if (windows) {
      unawaited(
        Process.run('taskkill', [
          '/pid',
          '${process.pid}',
          '/t',
          '/f',
        ]).then<void>((_) {}, onError: (_) => process.kill()),
      );
    } else if (Directory('/proc').existsSync()) {
      // Every program under it, however deep: PRoot ignores the signal
      // itself and ends once the programs it runs have.
      final tree = descendants(process.pid);
      for (final (pid, _) in tree) {
        Process.killPid(pid);
      }
      process.kill();
      // One that ignores SIGTERM is killed after a moment, unless its id
      // went to another program meanwhile.
      _force ??= Timer(const Duration(seconds: 3), () {
        for (final (pid, started) in tree) {
          if (startTime(pid) == started) {
            Process.killPid(pid, ProcessSignal.sigkill);
          }
        }
        process.kill(ProcessSignal.sigkill);
      });
    } else {
      unawaited(
        Process.run('pkill', [
          '-TERM',
          '-P',
          '${process.pid}',
        ]).then<void>((_) {}, onError: (_) {}).whenComplete(process.kill),
      );
    }
  }
}

/// The processes under [root], children before theirs, each with its
/// start time, read from [proc] (Linux and Android).
List<(int, int)> descendants(int root, {String proc = '/proc'}) {
  final children = <int, List<int>>{};
  final started = <int, int>{};
  final List<FileSystemEntity> entries;
  try {
    entries = Directory(proc).listSync();
  } on FileSystemException {
    return const [];
  }
  for (final entry in entries) {
    final pid = int.tryParse(entry.uri.pathSegments.lastWhere((s) => s != ''));
    if (pid == null) continue;
    final stat = _stat(pid, proc);
    if (stat == null) continue;
    children.putIfAbsent(stat.parent, () => []).add(pid);
    started[pid] = stat.started;
  }
  final found = <(int, int)>[];
  final queue = [...?children[root]];
  while (queue.isNotEmpty) {
    final pid = queue.removeAt(0);
    found.add((pid, started[pid]!));
    queue.addAll(children[pid] ?? const []);
  }
  return found;
}

/// When [pid] started, in clock ticks since boot, or null when it's gone.
int? startTime(int pid, {String proc = '/proc'}) => _stat(pid, proc)?.started;

/// A process's parent and start time from `/proc/<pid>/stat`. The name
/// in parentheses may hold spaces, so fields count from its end.
({int parent, int started})? _stat(int pid, String proc) {
  final String text;
  try {
    text = File('$proc/$pid/stat').readAsStringSync();
  } on FileSystemException {
    return null;
  }
  final fields = text.substring(text.lastIndexOf(')') + 2).split(' ');
  // After the name: state, ppid, … and the start time, field 22 overall.
  if (fields.length < 20) return null;
  final parent = int.tryParse(fields[1]);
  final started = int.tryParse(fields[19]);
  if (parent == null || started == null) return null;
  return (parent: parent, started: started);
}
