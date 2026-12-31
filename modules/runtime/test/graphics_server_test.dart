@TestOn('!windows')
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';

/// A server that makes its socket and, if [works], answers what is asked.
class _Server implements Process {
  _Server(this.path, {required this.works});

  final String path;
  final bool works;
  final heard = <int>[];
  final _exit = Completer<int>();
  ServerSocket? _socket;
  bool killed = false;

  Future<void> listen() async {
    final socket = _socket = await ServerSocket.bind(
      InternetAddress(path, type: InternetAddressType.unix),
      0,
    );
    socket.listen((client) {
      client.listen((bytes) {
        heard.addAll(bytes);
        works ? client.add([1, 0, 0, 0, 1, 0, 0, 0]) : client.destroy();
      }, onError: (_) {});
    });
  }

  Future<void> end(int code) async {
    await _socket?.close();
    if (!_exit.isCompleted) _exit.complete(code);
  }

  @override
  Future<int> get exitCode => _exit.future;

  @override
  Stream<List<int>> get stdout => const Stream.empty();

  @override
  Stream<List<int>> get stderr => const Stream.empty();

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed = true;
    unawaited(end(-15));
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory root;
  late List<_Server> started;
  late List<String> arguments;
  late GraphicsServer server;

  GraphicsServer make({bool works = true, Duration settled = Duration.zero}) =>
      GraphicsServer(
        executable: '/lib/libvirgl.so',
        root: root.path,
        settled: settled,
        patience: const Duration(seconds: 5),
        start: (executable, given, {workingDirectory, environment}) async {
          arguments = [executable, ...given];
          final process = _Server(given.last, works: works);
          started.add(process);
          await process.listen();
          return process;
        },
      );

  Future<void> until(bool Function() met) async {
    while (!met()) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  setUp(() {
    // Short: the path of a socket has little room.
    root = Directory.systemTemp.createTempSync('g');
    Directory('${root.path}/tmp').createSync();
    started = [];
  });

  tearDown(() async {
    server.dispose();
    for (final process in started) {
      await process.end(0);
    }
    root.deleteSync(recursive: true);
  });

  test('it starts when wanted, and is ready once the chip answered', () async {
    server = make();
    expect(server.state, GraphicsState.off);
    expect(started, isEmpty);

    server.setWanted(true);
    expect(server.ready, isFalse);
    await until(() => server.ready);
    expect(arguments, [
      '/lib/libvirgl.so',
      '--use-egl-surfaceless',
      '--use-gles',
      '--socket-path',
      '${root.path}/tmp/.virgl_test',
    ]);
    // A context for "otter", then what the chip can do.
    expect(started.single.heard, [
      ...[6, 0, 0, 0, 8, 0, 0, 0],
      ...'otter'.codeUnits,
      0,
      ...[0, 0, 0, 0, 1, 0, 0, 0],
    ]);
  });

  test('turned off, it stays for the programs that draw with it', () async {
    server = make();
    server.setWanted(true);
    await until(() => server.ready);

    server.setWanted(false);
    expect(server.ready, isFalse);
    expect(started.single.killed, isFalse);

    server.setWanted(true);
    expect(server.ready, isTrue);
    expect(started, hasLength(1));
  });

  test('a chip that gives no context is left alone', () async {
    server = make(works: false);
    server.setWanted(true);
    await until(() => server.state == GraphicsState.failed);
    expect(server.ready, isFalse);
    expect(started.single.killed, isTrue);
  });

  test('a program that is not there is no crash', () async {
    server = GraphicsServer(
      executable: '${root.path}/missing',
      root: root.path,
    );
    server.setWanted(true);
    await until(() => server.state == GraphicsState.failed);
  });

  test('after a crash it starts again, past a socket left behind', () async {
    server = make();
    server.setWanted(true);
    await until(() => server.ready);

    await started.single.end(-11);
    await until(() => started.length == 2 && server.ready);
  });

  test('one that ends at once does not start over and over', () async {
    server = make(settled: const Duration(minutes: 1));
    server.setWanted(true);
    await until(() => server.ready);

    await started.single.end(-11);
    await until(() => server.state == GraphicsState.failed);
    expect(started, hasLength(1));
  });
}
