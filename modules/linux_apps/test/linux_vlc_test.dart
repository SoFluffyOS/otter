import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// Debian runs on Android and Linux.
final skip = Platform.isWindows ? 'There is no Debian on Windows' : false;

void main() {
  late Directory temp;
  late String root;
  late List<String> started;
  late LinuxVlc vlc;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('otter_vlc');
    root = temp.path;
    started = [];
    vlc = LinuxVlc(
      root: root,
      start: (command) async {
        started.add(command);
        return 0;
      },
    );
  });
  tearDown(() => temp.deleteSync(recursive: true));

  File inDebian(String path) => File('$root/$path');

  /// Puts a VLC in Debian that says [says], and was built at [built].
  void install(String says, DateTime built) {
    final file = inDebian('usr/bin/vlc')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '#!/bin/sh\n# geteuid\n'
        'echo $says "\$VLC_PLUGIN_PATH" "\$@"\n',
      )
      ..setLastModifiedSync(built);
    Process.runSync('/bin/chmod', ['755', file.path]);
  }

  /// Runs Otter's `vlc` as Debian would, its folders put in the temporary
  /// one.
  ProcessResult run(List<String> arguments) {
    final script = File('$root/run')
      ..writeAsStringSync(
        inDebian('usr/local/bin/vlc')
            .readAsStringSync()
            .replaceAll('/usr/', '$root/usr/'),
      );
    return Process.runSync('/bin/sh', [script.path, ...arguments]);
  }

  test('it waits for VLC, and is written once', () {
    vlc.check();
    expect(inDebian('usr/local/bin/vlc').existsSync(), isFalse);
    install('1', DateTime(2026));
    vlc
      ..check()
      ..check();
    expect(started, ['chmod 755 /usr/local/bin/vlc']);
  }, skip: skip);

  test('a person\'s own stays', () {
    install('1', DateTime(2026));
    inDebian('usr/local/bin/vlc')
      ..createSync(recursive: true)
      ..writeAsStringSync('mine');
    vlc.check();
    expect(inDebian('usr/local/bin/vlc').readAsStringSync(), 'mine');
    expect(started, isEmpty);
  }, skip: skip);

  test('it starts a copy that doesn\'t mind root and finds its plugins', () {
    Directory('$root/usr/lib/arm/vlc/plugins').createSync(recursive: true);
    install('1', DateTime(2026));
    vlc.check();
    expect(
      run(['--loop', 'a b.mp4']).stdout,
      '1 $root/usr/lib/arm/vlc/plugins --loop a b.mp4\n',
    );
    final copy = inDebian('usr/local/lib/otter/vlc');
    expect(copy.readAsStringSync(), contains('getppid'));
    expect(inDebian('usr/bin/vlc').readAsStringSync(), contains('geteuid'));

    // An update, built before the copy was made.
    install('2', DateTime(2026, 2));
    expect(run([]).stdout, startsWith('2 '));
    // And one that's older.
    install('3', DateTime(2025));
    expect(run([]).stdout, startsWith('3 '));

    inDebian('usr/bin/vlc').deleteSync();
    final gone = run([]);
    expect(gone.exitCode, 127);
    expect(gone.stderr, contains('apt install vlc'));
  }, skip: skip);
}
