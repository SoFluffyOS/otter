import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/process_tree.dart';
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
      final tree = stopTree(process.pid);
      process.kill();
      // One that ignores SIGTERM is killed after a moment.
      _force ??= Timer(const Duration(seconds: 3), () {
        forceTree(tree);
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
