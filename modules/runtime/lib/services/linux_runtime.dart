import 'package:otter_runtime/services/terminal_session.dart';

/// What runs the commands typed in Otter's Terminal.
enum RuntimeKind {
  /// The device's own shell and tools, such as Android's toybox.
  nativeTools,

  /// Debian, installed by Otter and run under PRoot.
  debian,

  /// Nothing here can run commands, as in a browser.
  unavailable,
}

/// One line a command printed. A [partial] line ended in a bare carriage
/// return: the command draws over it with its next line on the same
/// stream, as a progress meter does.
typedef RuntimeLine = ({String text, bool error, bool partial});

/// A command that runs, or ran, in a runtime.
abstract interface class RuntimeRun {
  /// What it prints, a line at a time, its errors among the rest.
  Stream<RuntimeLine> get output;

  /// How it ended: 0 for success. Completes after the last line.
  Future<int> get exitCode;

  /// Ends it early.
  void stop();
}

/// Runs Otter's Terminal, and commands Otter itself starts.
///
/// Otter keeps every runtime behind this adapter, so a later one, such as
/// Debian under PRoot, can take the place of the device's own tools
/// without the Terminal changing.
abstract interface class LinuxRuntime {
  RuntimeKind get kind;

  /// The runtime as a person reads it, such as "Android's own tools", in
  /// the language on screen.
  String get name;

  /// Why it can't run commands, in the language on screen, or null when
  /// it can.
  String? get unavailable;

  /// The folder the Terminal starts in.
  Future<String> home();

  /// Opens a shell in a terminal of [size], in [home]. Throws a
  /// [TerminalStartException] when it can't start.
  Future<TerminalSession> open(TerminalSize size);

  /// What its commands call [hostPath], a file or folder of this device, or
  /// null when they can't reach it.
  String? pathFor(String hostPath);

  /// The file or folder of this device that its commands call [path], which
  /// needn't exist, or null when it isn't the device's.
  String? hostPathFor(String path);

  /// Starts [command] on its own, outside a terminal, in [folder]. Programs
  /// that wait for typed input get none.
  RuntimeRun run(String command, {required String folder});
}
