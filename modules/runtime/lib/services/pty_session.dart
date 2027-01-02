import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_pty2/flutter_pty2.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_runtime/services/terminal_session.dart';

/// What to start in a terminal device.
typedef PtyCommand = ({
  String executable,
  List<String> arguments,
  String? folder,

  /// Added to Otter's own environment.
  Map<String, String> environment,
});

/// Starts [command] in a terminal device of [size], or throws a
/// [TerminalStartException].
typedef PtyStarter = Future<TerminalSession> Function(
  PtyCommand command,
  TerminalSize size,
);

/// What tells programs which codes the Terminal understands.
const terminalEnvironment = {
  'TERM': 'xterm-256color',
  'COLORTERM': 'truecolor',
};

/// A shell in a pseudo-terminal, so programs that draw the whole screen or
/// ask for typed input work as in any terminal.
class PtyTerminalSession implements TerminalSession {
  PtyTerminalSession._(this._pty);

  static Future<TerminalSession> start(
    PtyCommand command,
    TerminalSize size,
  ) async {
    try {
      return PtyTerminalSession._(
        await Pty.spawn(
          PtySpawnOptions(
            executable: command.executable,
            arguments: command.arguments,
            workingDirectory: command.folder,
            environment: PtyEnvironment.inherit(
              overrides: {...terminalEnvironment, ...command.environment},
            ),
            size: PtySize(columns: size.columns, rows: size.rows),
          ),
        ),
      );
    } on PtyException catch (error) {
      throw TerminalStartException(error.message);
    }
  }

  final PtySession _pty;
  Future<void>? _closing;

  @override
  Stream<Uint8List> get output => _pty.output;

  @override
  late final Future<int> exitCode = _pty.done.then(
    (exit) => switch (exit) {
      PtyExitCode(:final code) => code,
      // As a shell counts a program a signal ended.
      PtySignalExit(:final signal) => 128 + signal,
    },
    // The process that waits for the shell was killed, and the shell with
    // it. Android does that when too many run.
    onError: (Object _) => 128 + ProcessSignal.sigkill.signalNumber,
  );

  @override
  bool get busy => runsPrograms(_pty.pid);

  @override
  void write(Uint8List data) => unawaited(
    // The shell may end while something is typed.
    _pty.input.write(data).catchError((_) {}, test: (e) => e is PtyException),
  );

  @override
  void resize(TerminalSize size) {
    try {
      _pty.resize(PtySize(columns: size.columns, rows: size.rows));
    } on PtyException {
      // The shell has just ended.
    }
  }

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    // Closing kills the shell alone. Under PRoot that would leave its
    // programs behind, so they are asked to end first, as when a terminal
    // hangs up.
    final tree = stopTree(_pty.pid, ProcessSignal.sighup);
    if (tree.isNotEmpty) {
      Process.killPid(_pty.pid, ProcessSignal.sighup);
      await _pty.processExit
          .then<void>((_) {})
          .timeout(const Duration(seconds: 1), onTimeout: () {})
          .catchError((_) {}, test: (e) => e is PtyException);
      forceTree(tree);
    }
    await _pty.close();
  }
}
