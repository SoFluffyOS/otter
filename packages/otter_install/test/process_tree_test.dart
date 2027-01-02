import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';

void main() {
  late Directory proc;

  setUp(() => proc = Directory.systemTemp.createTempSync('otter_proc'));
  tearDown(() => proc.deleteSync(recursive: true));

  /// A process [pid] named [name] under [parent], started at [started].
  void process(int pid, String name, int parent, int started) {
    // pid (name) state ppid, fields 5 to 21, then the start time (22).
    final rest = List.filled(17, '0').join(' ');
    File('${proc.path}/$pid/stat')
      ..createSync(recursive: true)
      ..writeAsStringSync('$pid ($name) S $parent $rest $started 0 0');
  }

  test('a stop reaches every program under the shell, however deep', () {
    process(10, 'libproot.so', 1, 100);
    process(11, 'sh', 10, 101);
    process(12, 'timeout', 11, 102);
    process(13, 'a (weird) name', 12, 103);
    process(20, 'other', 1, 200);
    Directory('${proc.path}/self').createSync();

    expect(descendants(10, proc: proc.path), [(11, 101), (12, 102), (13, 103)]);
    expect(descendants(20, proc: proc.path), isEmpty);
    expect(startTime(13, proc: proc.path), 103);
    expect(startTime(99, proc: proc.path), isNull);
  });

  test('a shell runs something, or waits for a command', () {
    bool runs(int root) => runsPrograms(root, proc: proc.path);
    // In Debian, under PRoot.
    process(10, 'libproot.so', 1, 100);
    expect(runs(10), isFalse, reason: 'the shell is on its way');
    process(11, 'bash', 10, 101);
    expect(runs(10), isFalse);
    process(12, 'apt', 11, 102);
    expect(runs(10), isTrue);
    // Left behind by the shell, a program belongs to PRoot.
    process(12, 'server', 10, 102);
    expect(runs(10), isTrue);

    // Android's own shell.
    process(20, 'sh', 1, 200);
    expect(runs(20), isFalse);
    process(21, 'ping', 20, 201);
    expect(runs(20), isTrue);
    expect(runs(99), isFalse, reason: 'it ended');
  });
}
