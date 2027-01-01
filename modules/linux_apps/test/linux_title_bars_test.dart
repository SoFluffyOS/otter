import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// Debian runs on Android and Linux.
final skip = Platform.isWindows ? 'There is no Debian on Windows' : false;

void main() {
  test('title bars that programs draw get the buttons of Otter\'s', () {
    final root = Directory.systemTemp.createTempSync('otter_bars').path;
    addTearDown(() => Directory(root).deleteSync(recursive: true));
    final ran = <String>[];
    final bars = LinuxTitleBars(
      root: root,
      start: (command) async {
        ran.add(command);
        return 0;
      },
    )..check();
    final folder = Directory('$root/usr/share/glib-2.0/schemas');
    final file = File('${folder.path}/90_otter.gschema.override');
    expect(file.existsSync(), isFalse, reason: 'no GTK program yet');

    File('${folder.path}/org.gnome.desktop.wm.preferences.gschema.xml')
        .createSync(recursive: true);
    bars.check();
    expect(
      file.readAsStringSync(),
      contains("button-layout='appmenu:minimize,maximize,close'"),
    );
    expect(ran, [LinuxTitleBars.compile]);

    // It's there, and a person's own file stays.
    bars.check();
    file.writeAsStringSync('mine');
    bars.check();
    expect(file.readAsStringSync(), 'mine');
    expect(ran, hasLength(1));
  }, skip: skip);
}
