@TestOn('!windows')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

void main() {
  late Directory folder;
  late WindowsFolders folders;
  late HttpServer server;
  late File unpacker;

  /// What the server gives, and the ranges it was asked for.
  final bytes = utf8.encode('Windows, as Microsoft made it. ' * 100);
  late List<String?> ranges;

  /// Holds the server's answer back after some bytes.
  Completer<void>? held;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('otter_windows');
    folders = WindowsFolders(folder.path);
    ranges = [];
    held = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final range = request.headers.value('range');
      ranges.add(range);
      final from = range == null
          ? 0
          : int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
      final response = request.response
        // So a part of the answer goes out at once.
        ..bufferOutput = false
        ..statusCode = range == null ? 200 : 206
        ..contentLength = bytes.length - from;
      try {
        if (held case final wait?) {
          response.add(bytes.sublist(from, from + 1000));
          await response.flush();
          await wait.future;
          response.add(bytes.sublist(from + 1000));
        } else {
          response.add(bytes.sublist(from));
        }
        await response.close();
      } on Exception {
        // Otter hung up.
      }
    });
    // Lists editions like the real one, and unpacks two files.
    unpacker = File('${folder.path}/unpacker')
      ..writeAsStringSync(r'''
#!/bin/sh
if [ "$1" = list ]; then
  printf '1\tCore\tHome\ten-US\t12\t26300\tClient\n'
  printf '3\tProfessional\tPro\ten-US\t9\t26300\tClient\n'
  printf '6\tProfessional\tPro\ten-US\t12\t26300\tClient\n'
  exit 0
fi
[ "$3" = 6 ] || { echo "error wrong edition $3"; exit 1; }
if [ -f "$0.fail" ]; then echo 'error The image is damaged.'; exit 1; fi
echo 'total 200'
mkdir -p "$4/Windows/System32"
echo 'done 100'
echo x > "$4/Windows/System32/ntdll.dll"
echo 'done 200'
echo ok
''');
    await Process.run('chmod', ['+x', unpacker.path]);
  });

  tearDown(() async {
    await server.close(force: true);
    folder.deleteSync(recursive: true);
  });

  WindowsDownloadInstaller installer({String? sum, int? free}) =>
      WindowsDownloadInstaller(
        folders,
        unpacker: unpacker.path,
        space: (_) async => free,
        pause: const Duration(milliseconds: 5),
        image: WindowsImage(
          url: 'http://127.0.0.1:${server.port}/files/windows.esd',
          size: bytes.length,
          sha256: sum ?? '${sha256.convert(bytes)}',
          build: '26300',
          unpacked: 5000,
        ),
      );

  test('downloads, checks and unpacks Windows', () async {
    final windows = installer();
    expect(await windows.installed(), isNull);
    final steps = <WindowsProgress>[];
    final info = await windows.install(
      cancel: InstallCancel(),
      onProgress: steps.add,
    );
    expect(info.build, '26300');
    expect((await windows.installed())!.build, '26300');
    expect(File(folders.proof).existsSync(), isTrue);
    expect(File(folders.image).existsSync(), isFalse, reason: 'not needed now');
    expect({for (final p in steps) p.step}, WindowsStep.values.toSet());
    expect(steps.last, (step: WindowsStep.unpack, done: 200, total: 200));

    await windows.remove();
    expect(await windows.installed(), isNull);
    expect(Directory(folders.windows).existsSync(), isFalse);
  });

  test('a stopped download goes on where it was', () async {
    final windows = installer();
    final cancel = InstallCancel();
    held = Completer();
    await expectLater(
      windows.install(
        cancel: cancel,
        onProgress: (p) {
          if (p.done >= 1000) cancel.cancel();
        },
      ),
      throwsA(isA<InstallCancelled>()),
    );
    held!.complete();
    held = null;
    expect(await windows.downloaded(), 1000);
    await windows.install(cancel: InstallCancel(), onProgress: (_) {});
    expect(ranges, [null, 'bytes=1000-']);
    expect(await windows.installed(), isNotNull);
  });

  test('another file than Microsoft\'s is deleted, never unpacked', () async {
    final windows = installer(sum: '0' * 64);
    await expectLater(
      windows.install(cancel: InstallCancel(), onProgress: (_) {}),
      throwsA(_failure(WindowsProblem.checksum)),
    );
    expect(await windows.downloaded(), 0);
    expect(Directory(folders.unpacking).existsSync(), isFalse);
    expect(await windows.installed(), isNull);
  });

  test('without the room nothing is downloaded', () async {
    final windows = installer(free: 6000);
    await expectLater(
      windows.install(cancel: InstallCancel(), onProgress: (_) {}),
      throwsA(
        _failure(WindowsProblem.space)
            .having((e) => e.needed, 'needed', bytes.length + 5000)
            .having((e) => e.free, 'free', 6000),
      ),
    );
    expect(ranges, isEmpty);
  });

  test('an unpacker that fails says why, and the image stays', () async {
    File('${unpacker.path}.fail').createSync();
    final windows = installer();
    await expectLater(
      windows.install(cancel: InstallCancel(), onProgress: (_) {}),
      throwsA(
        _failure(WindowsProblem.unpack)
            .having((e) => e.details, 'details', 'The image is damaged.'),
      ),
    );
    expect(await windows.downloaded(), bytes.length);
    expect(await windows.installed(), isNull);
  });

  test('the engine\'s programs go into Windows where they changed', () async {
    Directory('${folders.root}/Windows/System32').createSync(recursive: true);
    final asked = <String>[];
    final engine = PocketNtEngine(
      folders,
      folder.path,
      guest: (name) async {
        asked.add(name);
        return Uint8List.fromList(name.codeUnits);
      },
    );
    await engine.updateGuests();
    final shell = File('${folders.root}/Windows/System32/pntshell.exe');
    expect(shell.readAsStringSync(), 'pntshell.exe');
    // Without a folder for 32-bit programs, theirs aren't read.
    expect(asked, isNot(contains('pntd3d32.dll')));
    final written = shell.statSync().modified;
    await engine.updateGuests();
    expect(shell.statSync().modified, written);
  });

  test('a graphics chip that doesn\'t fit isn\'t used', () {
    expect(PocketNtEngine.graphicsFor(''), {'POCKETNT_GPU': '0'});
    expect(PocketNtEngine.graphicsFor('gpu Mali\nok\n'), isEmpty);
    expect(
      PocketNtEngine.graphicsFor('\n[gpu] draws the older way\ngpu X\nok\n'),
      {'POCKETNT_GPU_OLD': '1'},
    );
  });
}

TypeMatcher<WindowsInstallFailed> _failure(WindowsProblem problem) =>
    isA<WindowsInstallFailed>().having((e) => e.problem, 'problem', problem);
