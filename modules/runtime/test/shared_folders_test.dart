import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/shared_binds.dart';

/// Debian runs under PRoot, on Android and Linux, and a path of Windows has a
/// colon in it.
final skip = Platform.isWindows ? 'There is no PRoot on Windows' : false;

void main() {
  late Directory temp;
  late String root;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('otter_shared');
    root = '${temp.path}/debian';
    Directory('$root/root').createSync(recursive: true);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  HostFolder folder(String path, String name) {
    Directory('${temp.path}/$path').createSync(recursive: true);
    return HostFolder(
      path: '${temp.path}/$path',
      name: name,
      labelOf: () => name,
      icon: const IconData(0),
    );
  }

  List<String> shown() => [
    for (final entry in Directory('$root/root/Shared').listSync())
      entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
  ]..sort();

  test('shared folders show in one place, each under its own name', () {
    final downloads = folder('phone/Download', 'Download');
    final card = folder('card/Download', 'Download');
    expect(sharedBinds(root, [downloads, card, folder('b', 'A/B:C')]), [
      ('${temp.path}/phone/Download', '/root/Shared/Download'),
      ('${temp.path}/card/Download', '/root/Shared/Download 2'),
      ('${temp.path}/b', '/root/Shared/A B C'),
    ]);
    expect(shown(), ['A B C', 'Download', 'Download 2']);
  }, skip: skip);

  test('what is gone or could be misread is left out', () {
    final gone = folder('card', 'card');
    Directory(gone.path).deleteSync();
    expect(sharedBinds(root, [gone, folder('a:b', 'odd')]), isEmpty);
    expect(Directory('$root/root/Shared').existsSync(), isFalse);
  }, skip: skip);

  test('a folder that is no longer shared goes, and nothing in it', () {
    final music = folder('Music', 'Music'), pictures = folder('P', 'Pictures');
    File('${music.path}/song').createSync();
    sharedBinds(root, [music, pictures]);
    // The person made this one inside Debian.
    File('$root/root/Shared/mine/file').createSync(recursive: true);
    sharedBinds(root, [pictures]);
    expect(shown(), ['Pictures', 'mine']);
    sharedBinds(root, const []);
    expect(shown(), ['mine']);
    expect(File('${music.path}/song').existsSync(), isTrue);
  }, skip: skip);

  test('programs are told which shared folder is for what', () {
    final file = File('$root/root/.config/user-dirs.dirs');
    List<String> named() => file.readAsLinesSync().skip(1).toList();
    sharedBinds(root, [folder('a/Notes', 'Notes')]);
    expect(file.existsSync(), isFalse);

    final downloads = folder('a/Download', 'Download');
    final films = folder('a/Movies', 'Movies');
    final card = folder('card/Download', 'Download');
    sharedBinds(root, [downloads, films, card]);
    expect(named(), [
      'XDG_DOWNLOAD_DIR="/root/Shared/Download"',
      'XDG_VIDEOS_DIR="/root/Shared/Movies"',
    ]);

    // Those inside a folder shared whole, unless they are shared too.
    folder('phone/Download', 'Download');
    folder('phone/Music', 'Music');
    sharedBinds(root, [folder('phone', 'Phone'), downloads]);
    expect(named(), [
      'XDG_DOWNLOAD_DIR="/root/Shared/Download"',
      'XDG_MUSIC_DIR="/root/Shared/Phone/Music"',
    ]);
    sharedBinds(root, [folder('phone', r'My $HOME')]);
    expect(file.existsSync(), isFalse, reason: 'a shell would change it');

    sharedBinds(root, const []);
    expect(file.existsSync(), isFalse);
    file.writeAsStringSync('XDG_MUSIC_DIR="/srv"\n');
    sharedBinds(root, [downloads]);
    expect(file.readAsStringSync(), 'XDG_MUSIC_DIR="/srv"\n');
  }, skip: skip);

  test('Debian has its own name for what is in a shared folder', () {
    final phone = folder('phone', 'Phone');
    final downloads = folder('phone/Download', 'Download');
    String? path(String host) =>
        debianPath('${temp.path}/$host', root, [phone, downloads]);
    expect(path('phone'), '/root/Shared/Phone');
    expect(path('phone/a b/c.txt'), '/root/Shared/Phone/a b/c.txt');
    expect(path('phone/Download/d'), '/root/Shared/Download/d');
    expect(path('phones/a'), isNull);
    expect(path('debian/etc/hosts'), '/etc/hosts', reason: 'its own file');
    expect(debianPath('${phone.path}/a', root, const []), isNull);
  }, skip: skip);

  test('what Debian calls a file leads back to the device', () {
    String? path(String guest) => devicePath(guest, const [
      ('/data/debian', '/'),
      ('/data/run', '/run/user/0'),
      ('/sdcard/Music', '/root/Shared/Music'),
    ]);
    expect(path('/tmp/a b.png'), '/data/debian/tmp/a b.png');
    expect(path('/'), '/data/debian');
    expect(path('/run/user/0/x'), '/data/run/x');
    expect(path('/root/Shared/Music'), '/sdcard/Music');
    expect(path('/root/Shared/Music/a/b.jpg'), '/sdcard/Music/a/b.jpg');
    expect(path('/root/Shared/Musical'), '/data/debian/root/Shared/Musical');
    expect(path('/tmp/../../etc/hosts'), '/data/debian/etc/hosts');
    expect(path('/proc/self/mem'), isNull);
    expect(path('a.png'), isNull);
  }, skip: skip);
}
