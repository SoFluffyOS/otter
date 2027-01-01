import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/services/file_types.dart';

void main() {
  test('a name says its types, as in Debian\'s database', () {
    final root = Directory.systemTemp.createTempSync('otter_types').path;
    addTearDown(() => Directory(root).deleteSync(recursive: true));
    expect(readFileTypes(root).of('a.png'), isEmpty);

    void write(String name, String text) => File('$root/usr/share/mime/$name')
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
    write('globs2', '''
# This file was automatically generated
50:application/vnd.oasis.opendocument.text:*.odt
50:application/vnd.oasis.opendocument.text:*.odt
50:image/png:*.png
40:image/apng:*.png
50:image/svg+xml:*.svg
50:text/x-c++src:*.C:cs
50:text/x-csrc:*.c
50:text/vnd.trolltech.linguist:*.ts
50:video/mp2t:*.ts
50:application/gzip:*.gz
50:application/x-compressed-tar:*.tar.gz
50:text/x-makefile:makefile
10:text/x-readme:readme*
50:application/x-trash:*.[0-9]
''');
    write('subclasses', '''
image/svg+xml application/xml
application/xml text/plain
application/x-compressed-tar application/gzip
''');
    write('aliases', 'image/svg image/svg+xml\n');

    final types = readFileTypes(root);
    expect(types.of('Letter.ODT'), ['application/vnd.oasis.opendocument.text']);
    expect(types.of('a.b.png'), ['image/png'], reason: 'the heavier one');
    expect(types.of('logo.svg'), [
      'image/svg+xml',
      'application/xml',
      'text/plain',
    ]);
    expect(types.of('main.c'), ['text/x-csrc', 'text/plain']);
    expect(types.of('x.ts').take(2), [
      'text/vnd.trolltech.linguist',
      'video/mp2t',
    ]);
    expect(types.of('old.tar.gz'), [
      'application/x-compressed-tar',
      'application/gzip',
    ]);
    expect(types.of('.png'), ['image/png']);
    expect(types.of('png'), isEmpty);
    expect(types.of('log.1'), isEmpty);
    expect(types.named('image/svg'), 'image/svg+xml');
    expect(types.named('image/png'), 'image/png');
  });
}
