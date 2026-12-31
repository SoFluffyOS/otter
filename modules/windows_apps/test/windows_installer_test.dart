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

  /// What the server gives, in four pieces, and which it was asked for.
  final bytes = utf8.encode('Windows, as Microsoft made it. ' * 100);
  const size = 1000;
  final sums = Uint8List.fromList([
    for (var at = 0; at < bytes.length; at += size)
      ...sha256.convert(piece(bytes, at ~/ size, size)).bytes,
  ]);
  late List<int> asked;

  /// Runs before the server answers for a piece. What it gives is sent.
  Future<List<int>> Function(int number, List<int> right)? answer;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('otter_windows');
    folders = WindowsFolders(folder.path);
    asked = [];
    answer = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final range = request.headers.value('range')!;
      final [from, last] = [
        for (final m in RegExp(r'\d+').allMatches(range)) int.parse(m[0]!),
      ];
      final number = from ~/ size;
      asked.add(number);
      List<int> part = bytes.sublist(from, last + 1);
      if (answer case final answer?) part = await answer(number, part);
      final response = request.response
        ..statusCode = 206
        ..headers.set('content-range', 'bytes $from-$last/${bytes.length}')
        ..contentLength = part.length;
      try {
        response.add(part);
        await response.close();
      } on Exception {
        // Otter hung up.
      }
    });
    // Asks for pieces like the real one: the first for the list of
    // editions, and all but the third for two files.
    unpacker = File('${folder.path}/unpacker')
      ..writeAsStringSync(r'''
#!/bin/sh
bring() {
  [ -f "$pieces/$1" ] || echo "need $1"
  while [ ! -f "$pieces/$1" ]; do read -r _ || exit 1; done
}
pieces=$2
bring 0
if [ "$1" = list ]; then
  printf '1\tCore\tHome\ten-US\t12\t26300\tClient\n'
  printf '3\tProfessional\tPro\ten-US\t9\t26300\tClient\n'
  printf '6\tProfessional\tPro\ten-US\t12\t26300\tClient\n'
  exit 0
fi
[ "$3" = 6 ] || { echo "error wrong edition $3"; exit 1; }
[ "$5" = --resume ] || { echo "error it starts over"; exit 1; }
if [ -f "$0.fail" ]; then echo 'error The image is damaged.'; exit 1; fi
to="$4/Windows/System32"
mkdir -p "$to"
if [ -f "$to/first.dll" ]; then
  echo 'pieces 3 3-3'
  echo 'total 100'
else
  echo 'pieces 3 0-1 3-3'
  echo 'total 200'
  bring 1
  cat "$pieces/0" "$pieces/1" > "$to/first.dll"
  rm "$pieces/0" "$pieces/1"
  echo 'used 0'
  echo 'used 1'
  echo 'done 100'
fi
bring 3
cat "$pieces/3" > "$to/ntdll.dll"
echo 'done 200'
echo ok
''');
    await Process.run('chmod', ['+x', unpacker.path]);
  });

  tearDown(() async {
    await server.close(force: true);
    folder.deleteSync(recursive: true);
  });

  WindowsDownloadInstaller installer({int? free}) => WindowsDownloadInstaller(
    folders,
    unpacker: unpacker.path,
    space: (_) async => free,
    pause: const Duration(milliseconds: 5),
    pieceSize: size,
    sums: (asset) async => asset == 'sums' ? sums : Uint8List(0),
    image: WindowsImage(
      url: 'http://127.0.0.1:${server.port}/files/windows.esd',
      size: bytes.length,
      sha256: '${sha256.convert(bytes)}',
      download: 3000,
      pieces: 'sums',
      build: '26300',
      unpacked: 6000,
    ),
  );

  test('downloads only what Windows needs, and unpacks it', () async {
    final windows = installer();
    expect(await windows.installed(), isNull);
    final steps = <WindowsProgress>[];
    final info = await windows.install(
      cancel: InstallCancel(),
      onProgress: steps.add,
    );
    expect(info.build, '26300');
    expect((await windows.installed())!.build, '26300');
    expect(asked.toSet(), {0, 1, 3}, reason: 'the third has nothing it uses');
    expect(asked, hasLength(3));
    final system = '${folders.root}/Windows/System32';
    expect(
      File('$system/first.dll').readAsBytesSync(),
      bytes.sublist(0, 2 * size),
    );
    expect(File(folders.proof).readAsBytesSync(), bytes.sublist(3 * size));
    expect(Directory(folders.pieces).existsSync(), isFalse);
    expect(
      steps,
      contains((step: WindowsStep.download, done: 3000, total: 3000)),
    );
    expect(steps.last, (step: WindowsStep.unpack, done: 200, total: 200));

    await windows.remove();
    expect(await windows.installed(), isNull);
    expect(Directory(folders.windows).existsSync(), isFalse);
  });

  test('a stopped install goes on where it was', () async {
    final windows = installer();
    final cancel = InstallCancel();
    final held = Completer<void>();
    answer = (number, right) async {
      if (number == 3) {
        // The rest is unpacked by now.
        while (!File('${folders.unpacking}/Windows/System32/first.dll')
            .existsSync()) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        cancel.cancel();
        await held.future;
      }
      return right;
    };
    await expectLater(
      windows.install(cancel: cancel, onProgress: (_) {}),
      throwsA(isA<InstallCancelled>()),
    );
    held.complete();
    answer = null;
    asked.clear();
    expect(await windows.downloaded(), 2000);
    final steps = <WindowsProgress>[];
    await windows.install(cancel: InstallCancel(), onProgress: steps.add);
    expect(asked, isNot(contains(1)));
    expect(steps.first.step, WindowsStep.check);
    expect(
      steps,
      contains((step: WindowsStep.download, done: 2000, total: 3000)),
    );
    expect(await windows.installed(), isNotNull);
  });

  test('a piece that comes wrong is asked for again', () async {
    var wrong = true;
    answer = (number, right) async {
      if (number != 1 || !wrong) return right;
      wrong = false;
      return List.filled(right.length, 0);
    };
    await installer().install(cancel: InstallCancel(), onProgress: (_) {});
    expect(asked.where((n) => n == 1), hasLength(2));
  });

  test('nothing but what Microsoft made is unpacked', () async {
    answer = (number, right) async => List.filled(right.length, 0);
    final windows = installer();
    await expectLater(
      windows.install(cancel: InstallCancel(), onProgress: (_) {}),
      throwsA(_failure(WindowsProblem.checksum)),
    );
    expect(File('${folders.pieces}/0').existsSync(), isFalse);
    expect(Directory(folders.unpacking).existsSync(), isFalse);
    expect(await windows.installed(), isNull);
  });

  test('without the room nothing is downloaded', () async {
    final windows = installer(free: 6000);
    await expectLater(
      windows.install(cancel: InstallCancel(), onProgress: (_) {}),
      throwsA(
        _failure(WindowsProblem.space)
            .having(
              (e) => e.needed,
              'needed',
              WindowsDownloadInstaller.spaceFor(windows.image),
            )
            .having((e) => e.free, 'free', 6000),
      ),
    );
    expect(asked, isEmpty);
  });

  test('an unpacker that fails says why, and the next try works', () async {
    final fail = File('${unpacker.path}.fail')..createSync();
    final windows = installer();
    await expectLater(
      windows.install(cancel: InstallCancel(), onProgress: (_) {}),
      throwsA(
        _failure(WindowsProblem.unpack)
            .having((e) => e.details, 'details', 'The image is damaged.'),
      ),
    );
    expect(await windows.installed(), isNull);
    fail.deleteSync();
    await windows.install(cancel: InstallCancel(), onProgress: (_) {});
    expect(await windows.installed(), isNotNull);
  });

  test('the image an older Otter kept is deleted, and "Delete download" '
      'leaves nothing', () async {
    File(folders.oldImage)
      ..createSync(recursive: true)
      ..writeAsStringSync('half of it');
    final windows = installer();
    expect(await windows.downloaded(), 0);
    expect(File(folders.oldImage).existsSync(), isFalse);
    Directory('${folders.unpacking}/Windows').createSync(recursive: true);
    File('${folders.pieces}/done')
      ..createSync(recursive: true)
      ..writeAsStringSync('2000');
    expect(await windows.downloaded(), 2000);
    await windows.discard();
    expect(await windows.downloaded(), 0);
    expect(Directory(folders.unpacking).existsSync(), isFalse);
  });

  test('there is a hash for each piece of the image', () {
    const image = WindowsImage.english;
    final asset = File(
      image.pieces.replaceFirst('packages/otter_windows_apps/', ''),
    );
    expect(
      asset.lengthSync(),
      (image.size / WindowsImage.pieceSize).ceil() * 32,
    );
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

Uint8List piece(List<int> bytes, int number, int size) =>
    Uint8List.fromList(bytes.skip(number * size).take(size).toList());

TypeMatcher<WindowsInstallFailed> _failure(WindowsProblem problem) =>
    isA<WindowsInstallFailed>().having((e) => e.problem, 'problem', problem);
