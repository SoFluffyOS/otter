import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/debian/deb_unpacker.dart';

/// An `ar` archive of [members], as dpkg-deb writes one.
Uint8List ar(Map<String, List<int>> members) {
  final out = BytesBuilder()..add(ascii.encode('!<arch>\n'));
  for (final MapEntry(:key, :value) in members.entries) {
    final header =
        '${key.padRight(16)}${'0'.padRight(12)}${'0'.padRight(6)}'
        '${'0'.padRight(6)}${'100644'.padRight(8)}'
        '${'${value.length}'.padRight(10)}`\n';
    out
      ..add(ascii.encode(header))
      ..add(value);
    if (value.length.isOdd) out.addByte(10);
  }
  return out.takeBytes();
}

ArchiveFile _file(String name, String text, {int mode = 0x1a4}) =>
    ArchiveFile.bytes(name, utf8.encode(text))..mode = mode;

ArchiveFile _link(String name, String target, {bool hard = false}) =>
    ArchiveFile.bytes(name, const [])
      ..symbolicLink = target
      ..isHardLink = hard
      ..mode = 0x1ff;

Uint8List tar(List<ArchiveFile> entries) {
  final archive = Archive();
  for (final entry in entries) {
    archive.add(entry);
  }
  return TarEncoder().encodeBytes(archive);
}

const _noLinks = 'Windows needs privileges to make links';

void main() {
  test('ar members are read with their padding', () {
    final members = readAr(
      ar({
        'debian-binary': ascii.encode('2.0\n'),
        'control.tar.xz': [1, 2, 3],
        'data.tar/': [4, 5],
      }),
    );
    expect(members.keys, ['debian-binary', 'control.tar.xz', 'data.tar']);
    expect(members['control.tar.xz'], [1, 2, 3]);
    expect(members['data.tar'], [4, 5]);
  });

  test('something that is not ar is refused', () {
    expect(
      () => readAr(Uint8List.fromList(utf8.encode('PK not an ar file'))),
      throwsA(isA<BadArchiveException>()),
    );
    final cut = ar({'data.tar': List.filled(40, 1)}).sublist(0, 80);
    expect(() => readAr(cut), throwsA(isA<BadArchiveException>()));
  });

  test('data.tar comes out of xz, gzip and plain packages', () {
    final data = tar([_file('./etc/motd', 'hello')]);
    for (final (name, bytes) in [
      ('data.tar.xz', XZEncoder().encodeBytes(data)),
      ('data.tar.gz', GZipEncoder().encodeBytes(data)),
      ('data.tar', data),
    ]) {
      expect(
        debData(ar({'debian-binary': ascii.encode('2.0\n'), name: bytes})),
        data,
        reason: name,
      );
    }
    expect(
      () => debData(
        ar({
          'data.tar.lz': [1],
        }),
      ),
      throwsA(isA<BadArchiveException>()),
    );
    expect(
      () => debData(
        ar({
          'control.tar': [1],
        }),
      ),
      throwsA(isA<BadArchiveException>()),
    );
  });

  group('unpacking into a root', () {
    late Directory root;
    late RootfsWriter writer;

    setUp(() {
      root = Directory.systemTemp.createTempSync('otter_root');
      writer = RootfsWriter(root.path);
    });

    tearDown(() => root.deleteSync(recursive: true));

    String read(String path) => File('${root.path}/$path').readAsStringSync();

    test('files, folders, links and hard links land inside', () {
      writer
        ..link('bin', 'usr/bin')
        ..unpackTar(
          tar([
            ArchiveFile.directory('./usr/'),
            ArchiveFile.directory('./bin/'),
            _file('./bin/sh', '#!sh', mode: 0x1ed),
            _file('./usr/share/doc/a', 'doc'),
            _link('./usr/bin/dash', 'sh'),
            // Named from the link's folder, as the decoder gives it.
            _link('./usr/share/doc/b', 'a', hard: true),
          ]),
        )
        ..finish();
      // Through the merged-/usr link.
      expect(read('usr/bin/sh'), '#!sh');
      expect(Link('${root.path}/bin').targetSync(), 'usr/bin');
      expect(Link('${root.path}/usr/bin/dash').targetSync(), 'sh');
      // A copy, not a link.
      expect(
        FileSystemEntity.typeSync(
          '${root.path}/usr/share/doc/b',
          followLinks: false,
        ),
        FileSystemEntityType.file,
      );
      expect(read('usr/share/doc/b'), 'doc');
      expect(File('${root.path}/usr/bin/sh').statSync().mode & 0x1ff, 0x1ed);
    }, skip: Platform.isWindows ? _noLinks : false);

    test('nothing escapes the root', () {
      writer
        ..link('usr/lib/alt', '/etc')
        ..unpackTar(
          tar([
            _file('../../escape', 'no'),
            _file('./usr/lib/alt/passwd', 'root:x:0:0'),
          ]),
        );
      // `..` stops at the root, and an absolute link starts again there.
      expect(read('escape'), 'no');
      expect(read('etc/passwd'), 'root:x:0:0');
      expect(File('${root.parent.path}/escape').existsSync(), isFalse);
    }, skip: Platform.isWindows ? _noLinks : false);

    test('a link replaces a file and a file replaces a link', () {
      writer
        ..write('usr/bin/awk', 'old')
        ..unpackTar(tar([_link('./usr/bin/awk', '/etc/alternatives/awk')]));
      expect(
        Link('${root.path}/usr/bin/awk').targetSync(),
        '/etc/alternatives/awk',
      );
      writer.unpackTar(tar([_file('./usr/bin/awk', 'real')]));
      expect(read('usr/bin/awk'), 'real');
      expect(
        FileSystemEntity.typeSync(
          '${root.path}/usr/bin/awk',
          followLinks: false,
        ),
        FileSystemEntityType.file,
      );
    }, skip: Platform.isWindows ? _noLinks : false);
  });
}
