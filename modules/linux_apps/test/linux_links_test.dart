import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// Debian runs on Android and Linux.
final skip = Platform.isWindows ? 'There is no Debian on Windows' : false;

void main() {
  late Directory temp;
  late String root, run;
  late List<String> started;
  late List<Uri> opened;
  late DateTime now;
  late LinuxLinks links;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('otter_links');
    root = '${temp.path}/debian';
    run = '${temp.path}/run';
    started = [];
    opened = [];
    now = DateTime(2027);
    links = LinuxLinks(
      root: root,
      runtimeFolder: run,
      start: (command) async {
        started.add(command);
        return 0;
      },
      open: opened.add,
      clock: () => now,
    );
  });
  tearDown(() async {
    await links.dispose();
    temp.deleteSync(recursive: true);
  });

  File inDebian(String path) => File('$root/$path');

  /// Runs Otter's `xdg-open` as Debian would, its folders put in the
  /// temporary ones.
  Future<int> xdgOpen(String link) async {
    final script = File('${temp.path}/xdg-open')
      ..writeAsStringSync(
        inDebian('usr/local/bin/xdg-open')
            .readAsStringSync()
            .replaceAll('/run/user/0', run)
            .replaceAll('/usr/bin/xdg-open', '${temp.path}/real'),
      );
    final result = await Process.run(
      '/bin/sh',
      [script.path, link],
      environment: {'HOME': '${temp.path}/home'},
    );
    // The folder's news takes a moment.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return result.exitCode;
  }

  test('links open on the device once Debian is there', () async {
    links.check();
    expect(Directory(root).existsSync(), isFalse);
    Directory('$root/usr/local').createSync(recursive: true);
    links.check();
    expect(started, ['chmod 755 /usr/local/bin/xdg-open']);
    links.check();
    expect(started, hasLength(1), reason: 'it was there');

    expect(await xdgOpen('https://example.com/a?b=c d&é#f'), 0);
    expect(opened.single.host, 'example.com');
    expect(opened.single.fragment, 'f');
    expect(Directory('$run/otter-links').listSync(), isEmpty);
    expect(await xdgOpen('mailto:someone@example.com'), 0);
    expect(opened.last.scheme, 'mailto');
    // Files are for Debian's own, which isn't installed.
    expect(await xdgOpen('/root/a.txt'), 3);
    expect(opened, hasLength(2));
  }, skip: skip);

  test('a browser chosen in Debian stays', () async {
    Directory('$root/usr/local').createSync(recursive: true);
    links.check();
    final asked = File('${temp.path}/asked');
    final real = File('${temp.path}/real')
      ..writeAsStringSync('#!/bin/sh\nprintf %s "\$1" > ${asked.path}\n');
    Process.runSync('/bin/chmod', ['755', real.path]);
    expect(await xdgOpen('https://example.com'), 0);
    expect(opened, hasLength(1), reason: 'none is chosen');
    File('${temp.path}/home/.config/mimeapps.list')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '[Default Applications]\nx-scheme-handler/https=firefox.desktop\n',
      );
    expect(await xdgOpen('https://example.com/2'), 0);
    expect(opened, hasLength(1));
    expect(asked.readAsStringSync(), 'https://example.com/2');
  }, skip: skip);

  test('the person\'s own files stay, and Otter\'s are kept up', () {
    final own = inDebian('usr/local/bin/xdg-open')
      ..createSync(recursive: true)
      ..writeAsStringSync('#!/bin/sh\nmine\n');
    final entry = inDebian('usr/local/share/applications/otter-links.desktop')
      ..createSync(recursive: true)
      ..writeAsStringSync('# Written by Otter, which replaces it.\nold');
    links.check();
    expect(own.readAsStringSync(), contains('mine'));
    expect(started, isEmpty);
    expect(entry.readAsStringSync(), contains('x-scheme-handler/https;'));
  }, skip: skip);

  test('a program in a loop can\'t flood the device', () async {
    Directory('$root/usr/local').createSync(recursive: true);
    links.check();
    Future<void> leave(int count) async {
      for (var i = 0; i < count; i++) {
        File('$run/otter-links/$i').writeAsStringSync('https://example.com/$i');
      }
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }

    await leave(LinuxLinks.limit + 3);
    expect(opened, hasLength(LinuxLinks.limit));
    now = now.add(LinuxLinks.within);
    await leave(1);
    expect(opened, hasLength(LinuxLinks.limit + 1));
  }, skip: skip);

  test('only web and mail links open', () {
    for (final other in [
      '',
      'https:',
      'file:///etc/passwd',
      'intent://scan#Intent;end',
      'tel:123',
      'javascript:alert(1)',
      'example.com',
      'https://[bad',
    ]) {
      expect(LinuxLinks.linkIn(other), isNull, reason: other);
    }
    expect(LinuxLinks.linkIn(' HTTP://Example.com\n')!.host, 'example.com');
  });
}
