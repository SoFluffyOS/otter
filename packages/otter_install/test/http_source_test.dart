import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';

void main() {
  final content = Uint8List.fromList([
    for (var i = 0; i < 100000; i++) i * 7 & 0xff,
  ]);
  late HttpServer server;
  late HttpSource source;
  late Directory folder;
  late File file;
  final asked = <String?>[];

  setUp(() async {
    asked.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    source = HttpSource(
      Uri.parse('http://127.0.0.1:${server.port}/'),
      pause: const Duration(milliseconds: 1),
    );
    folder = Directory.systemTemp.createTempSync('otter_http');
    file = File('${folder.path}/sub/file');
  });
  tearDown(() async {
    source.close();
    await server.close(force: true);
    folder.deleteSync(recursive: true);
  });

  /// Answers ranges, breaking off after [most] bytes each time.
  void serve({int? most}) => server.listen((request) async {
    final range = request.headers.value('range');
    asked.add(range);
    final from = range == null
        ? 0
        : int.parse(range.substring(6, range.length - 1));
    final response = request.response
      ..statusCode = range == null ? 200 : 206
      ..contentLength = content.length - from;
    final rest = content.sublist(from);
    if (most == null || rest.length <= most) {
      response.add(rest);
      await response.close();
      return;
    }
    final socket = await response.detachSocket();
    socket.add(rest.sublist(0, most));
    await socket.flush();
    socket.destroy();
  });

  test('goes on where a broken connection stopped', () async {
    serve(most: 40000);
    final seen = <int>[];
    await source.download('x', file, size: content.length, progress: seen.add);
    expect(file.readAsBytesSync(), content);
    expect(asked.first, isNull);
    expect(asked.length, greaterThan(1));
    expect(seen.last, content.length);
    expect(seen, orderedEquals([...seen]..sort()));
  });

  test('goes on with an earlier download, and leaves a whole one', () async {
    serve();
    file
      ..createSync(recursive: true)
      ..writeAsBytesSync(content.sublist(0, 60000));
    await source.download('x', file, size: content.length);
    expect(asked, ['bytes=60000-']);
    expect(file.readAsBytesSync(), content);
    await source.download('x', file, size: content.length);
    expect(asked, hasLength(1));
  });

  test('a page of another size isn\'t taken for the file', () async {
    server.listen((request) async {
      request.response.write('Sign in to this network');
      await request.response.close();
    });
    await expectLater(
      reachNetwork(() => source.download('x', file, size: content.length)),
      throwsA(
        isA<NetworkFailed>().having(
          (e) => e.problem,
          'problem',
          NetworkProblem.serverError,
        ),
      ),
    );
    expect(file.existsSync(), isFalse);
  });

  test('a file that is gone isn\'t asked for again', () async {
    server.listen((request) async {
      asked.add(null);
      request.response.statusCode = 404;
      await request.response.close();
    });
    await expectLater(
      source.download('x', file, size: 10),
      throwsA(isA<HttpException>()),
    );
    expect(asked, hasLength(1));
  });

  test('gets a part, though a connection broke or went quiet', () async {
    final size = content.length;
    server.listen((request) async {
      asked.add(request.headers.value('range'));
      final response = request.response;
      switch (asked.length) {
        case 1:
          response
            ..statusCode = 206
            ..headers.set('content-range', 'bytes 500-1499/$size')
            ..contentLength = 1000;
          final socket = await response.detachSocket();
          socket.add(content.sublist(500, 700));
          await socket.flush();
          socket.destroy();
        case 2:
        // No answer at all.
        case 3:
          response.write('Sign in to this network');
          await response.close();
        default:
          response
            ..statusCode = 206
            ..headers.set('content-range', 'bytes 500-1499/$size')
            ..add(content.sublist(500, 1500));
          await response.close();
      }
    });
    final patient = HttpSource(
      source.base,
      pause: const Duration(milliseconds: 1),
      quiet: const Duration(milliseconds: 200),
    );
    addTearDown(patient.close);
    expect(
      await patient.part('x', from: 500, length: 1000, size: size),
      content.sublist(500, 1500),
    );
    expect(asked, List.filled(4, 'bytes=500-1499'));
  });

  test('cancelling works while nothing comes, and keeps what came', () async {
    server.listen((request) async {
      request.response.contentLength = content.length;
      final socket = await request.response.detachSocket();
      socket.add(content.sublist(0, 5000));
      await socket.flush();
      // And then nothing.
    });
    final cancel = InstallCancel();
    final done = source.download(
      'x',
      file,
      size: content.length,
      cancel: cancel,
      progress: (at) {
        if (at == 5000) Timer(const Duration(milliseconds: 20), cancel.cancel);
      },
    );
    await expectLater(done, throwsA(isA<InstallCancelled>()));
    expect(file.lengthSync(), 5000);
  });

  test('an unreachable server is named as such', () async {
    final port = server.port;
    await server.close(force: true);
    final gone = HttpSource(Uri.parse('http://127.0.0.1:$port/'));
    addTearDown(gone.close);
    await expectLater(
      reachNetwork(() => gone.fetch('x')),
      throwsA(
        isA<NetworkFailed>().having(
          (e) => e.problem,
          'problem',
          NetworkProblem.unreachable,
        ),
      ),
    );
  });
}
