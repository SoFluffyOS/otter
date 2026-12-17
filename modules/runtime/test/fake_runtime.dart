import 'dart:async';

import 'package:otter_runtime/otter_runtime.dart';

/// Prints what [script] says for each command, or holds it until stopped.
class FakeRuntime implements LinuxRuntime {
  FakeRuntime({this.script = const {}, this.folders = const {'/home/otter'}});

  final Map<String, (List<RuntimeLine>, int)> script;
  final Set<String> folders;
  final runs = <(String, String)>[];
  FakeRun? held;

  @override
  RuntimeKind get kind => RuntimeKind.nativeTools;

  @override
  String get name => 'test tools';

  @override
  String? get unavailable => null;

  @override
  Future<String> home() async => '/home/otter';

  @override
  Future<String?> resolveFolder(String from, String path) async {
    final target = path.isEmpty
        ? '/home/otter'
        : path.startsWith('/')
        ? path
        : '$from/$path';
    return folders.contains(target) ? target : null;
  }

  @override
  RuntimeRun run(String command, {required String folder}) {
    runs.add((command, folder));
    final run = FakeRun();
    if (script[command] case (final lines, final code)) {
      for (final line in lines) {
        run.lines.add(line);
      }
      run.end(code);
    } else {
      held = run;
    }
    return run;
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
