import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:otter_runtime/otter_runtime.dart';

/// Holds each command until the test ends it or it's stopped, and opens a
/// [FakeSession] for each terminal, or fails with [failure].
class FakeRuntime implements LinuxRuntime {
  FakeRuntime({this.failure, this.kind = RuntimeKind.nativeTools});

  String? failure;
  final runs = <(String, String)>[];
  FakeRun? held;
  final sessions = <FakeSession>[];

  FakeSession get session => sessions.last;

  @override
  final RuntimeKind kind;

  /// The folders it can't reach.
  final hidden = <String>{};

  @override
  String? pathFor(String hostPath) =>
      hidden.any(hostPath.startsWith) ? null : hostPath;

  @override
  String? hostPathFor(String path) => path;

  @override
  String get name => 'test tools';

  @override
  String? get unavailable => null;

  @override
  Future<String> home() async => '/home/otter';

  @override
  Future<TerminalSession> open(TerminalSize size) async {
    if (failure case final reason?) throw TerminalStartException(reason);
    final session = FakeSession(size);
    sessions.add(session);
    return session;
  }

  @override
  RuntimeRun run(String command, {required String folder}) {
    runs.add((command, folder));
    return held = FakeRun();
  }
}

class FakeRun implements RuntimeRun {
  final lines = StreamController<RuntimeLine>();
  final _exit = Completer<int>();

  void end(int code) {
    unawaited(lines.close());
    _exit.complete(code);
  }

  @override
  Stream<RuntimeLine> get output => lines.stream;

  @override
  Future<int> get exitCode => _exit.future;

  @override
  void stop() {
    if (!_exit.isCompleted) end(130);
  }
}

class FakeSession implements TerminalSession {
  FakeSession(this.size);

  TerminalSize size;
  bool closed = false;
  final _output = StreamController<Uint8List>();
  final _exit = Completer<int>();
  final _typed = BytesBuilder();

  /// What was typed since the last call.
  String takeTyped() => utf8.decode(_typed.takeBytes());

  void print(String text) => _output.add(utf8.encode(text));

  void printBytes(List<int> bytes) => _output.add(Uint8List.fromList(bytes));

  void end(int code) {
    unawaited(_output.close());
    _exit.complete(code);
  }

  @override
  bool busy = false;

  @override
  Stream<Uint8List> get output => _output.stream;

  @override
  Future<int> get exitCode => _exit.future;

  @override
  void write(Uint8List data) => _typed.add(data);

  @override
  void resize(TerminalSize size) => this.size = size;

  @override
  Future<void> close() async {
    closed = true;
    if (!_exit.isCompleted) end(129);
  }
}
