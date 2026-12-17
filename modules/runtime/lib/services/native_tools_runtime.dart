import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:otter_runtime/services/linux_runtime.dart';

/// Starts a program, as [Process.start] does.
typedef ProcessStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
});

/// The device's own shell: `/system/bin/sh` with toybox on Android, `sh`
/// on Linux and macOS, `cmd` on Windows. Nothing is installed.
class NativeToolsRuntime implements LinuxRuntime {
  NativeToolsRuntime({
    required this.locateHome,
    ProcessStarter? start,
    String? operatingSystem,
  }) : _start = start ?? _startProcess,
       _system = operatingSystem ?? Platform.operatingSystem;

  /// Finds the folder commands start in.
  final Future<String> Function() locateHome;

  @override
  Future<String> home() => locateHome();
  final ProcessStarter _start;
  final String _system;

  static Future<Process> _startProcess(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) =>
      Process.start(executable, arguments, workingDirectory: workingDirectory);

  @override
  RuntimeKind get kind => RuntimeKind.nativeTools;

  @override
  String get name => switch (_system) {
    'android' => 'Android\'s own tools',
    'windows' => 'Windows\' command prompt',
    _ => 'this computer\'s shell',
  };

  @override
  String? get unavailable => null;

  /// The shell and its arguments that run [command].
  (String, List<String>) shellFor(String command) => switch (_system) {
    'windows' => ('cmd', ['/c', command]),
    'android' => ('/system/bin/sh', ['-c', command]),
    _ => ('/bin/sh', ['-c', command]),
  };

  @override
  Future<String?> resolveFolder(String from, String path) async {
    final target = path.isEmpty
        ? Directory(await home())
        : Directory(path).isAbsolute
        ? Directory(path)
        : Directory('$from${Platform.pathSeparator}$path');
    try {
      if (!await target.exists()) return null;
      return await target.resolveSymbolicLinks();
    } on FileSystemException {
      return null;
    }
  }

  @override
  RuntimeRun run(String command, {required String folder}) {
    final (shell, arguments) = shellFor(command);
    return _ProcessRun(
      _start(shell, arguments, workingDirectory: folder),
      windows: _system == 'windows',
    );
  }
}

class _ProcessRun implements RuntimeRun {
  _ProcessRun(Future<Process> starting, {required this.windows}) {
    unawaited(_follow(starting));
  }

  final bool windows;
  final _lines = StreamController<RuntimeLine>();
  final _exit = Completer<int>();
  Process? _process;
  bool _stopped = false;

  @override
  Stream<RuntimeLine> get output => _lines.stream;

  @override
  Future<int> get exitCode => _exit.future;

  Future<void> _follow(Future<Process> starting) async {
    final Process process;
    try {
      process = await starting;
    } on ProcessException catch (error) {
      _lines.add((text: error.message, error: true));
      // Closing waits for a listener; nobody may be reading.
      unawaited(_lines.close());
      _exit.complete(127);
      return;
    }
    _process = process;
    if (_stopped) stop();
    // Nothing is typed into it: a program that asks for input ends.
    unawaited(process.stdin.close().catchError((_) {}));
    StreamSubscription<String> read(
      Stream<List<int>> stream, {
      required bool error,
    }) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((text) => _lines.add((text: text, error: error)));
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
