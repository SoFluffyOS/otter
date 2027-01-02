import 'dart:typed_data';

/// How many characters a terminal shows across and down.
typedef TerminalSize = ({int columns, int rows});

/// A shell running in a terminal device, or what it left when it ended.
abstract interface class TerminalSession {
  /// What the shell and its programs print, with the terminal's own codes
  /// for colors and cursor movement. Ends with the shell.
  Stream<Uint8List> get output;

  /// How the shell ended: 0 for success. Completes after the last output.
  Future<int> get exitCode;

  /// Whether the shell runs anything now, rather than wait for a command.
  bool get busy;

  /// Types [data], in the order given.
  void write(Uint8List data);

  void resize(TerminalSize size);

  /// Ends the shell and every program it started.
  Future<void> close();
}

/// A shell that couldn't start, with the system's own [message].
class TerminalStartException implements Exception {
  const TerminalStartException(this.message);

  final String message;

  @override
  String toString() => message;
}
