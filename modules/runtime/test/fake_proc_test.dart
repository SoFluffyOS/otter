import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/fake_proc.dart';
import 'package:otter_runtime/services/proot_runtime.dart';

void main() {
  test('the stand-ins cover what Android hides, per processor', () {
    final files = fakeProcFiles(processors: 4);
    expect(
      files.keys,
      containsAll([
        '/proc/stat',
        '/proc/uptime',
        '/proc/loadavg',
        '/proc/version',
        '/proc/vmstat',
      ]),
    );
    final stat = files['/proc/stat']!.split('\n');
    expect(stat.where((l) => RegExp(r'^cpu\d').hasMatch(l)), hasLength(4));
    expect(stat.first, startsWith('cpu  '));
    expect(
      files['/proc/loadavg'],
      matches(RegExp(r'^[\d.]+ [\d.]+ [\d.]+ \d+/\d+ \d+\n$')),
    );
    expect(fakeProcFiles(processors: 0)['/proc/stat'], contains('cpu0 '));
  });

  test('they are written once and bound over the real paths', () {
    final folder = Directory.systemTemp.createTempSync('otter_proc');
    addTearDown(() => folder.deleteSync(recursive: true));
    final binds = writeFakeProc('${folder.path}/');
    expect(binds.map((b) => b.$2), contains('/proc/uptime'));
    for (final (host, guest) in binds) {
      expect(File(host).readAsStringSync(), isNotEmpty, reason: guest);
    }
    final stamp = File(binds.first.$1).lastModifiedSync();
    expect(writeFakeProc('${folder.path}/').first.$1, binds.first.$1);
    expect(File(binds.first.$1).lastModifiedSync(), stamp);
  });

  test('PRoot gets the bindings only when the device hides /proc', () {
    final folder = Directory.systemTemp.createTempSync('otter_proc');
    addTearDown(() => folder.deleteSync(recursive: true));
    expect(prootBinds(const ProotBinary('/p'), '${folder.path}/'), isEmpty);
    final binds = prootBinds(
      const ProotBinary('/p', fakeProc: true),
      '${folder.path}/',
    );
    expect(binds, isNotEmpty);
    final arguments = prootArguments(
      root: '/r',
      folder: '/',
      command: ['true'],
      binds: binds,
      linkToSymlink: false,
    );
    expect(arguments, isNot(contains('--link2symlink')));
    expect(arguments, contains('${binds.first.$1}:${binds.first.$2}'));
    // After the device's own /proc, so the stand-ins win.
    expect(
      arguments.indexOf('/proc'),
      lessThan(arguments.indexOf('${binds.first.$1}:${binds.first.$2}')),
    );
  });
}
