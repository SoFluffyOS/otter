import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';

import 'fake_runtime.dart';

void main() {
  late Directory root;
  late FakeRuntime debian;
  late WindowLibraries libraries;

  setUp(() {
    root = Directory.systemTemp.createTempSync('otter_libraries');
    debian = FakeRuntime(folders: const {'/root'});
    libraries = WindowLibraries(debian: debian, root: root.path);
  });
  tearDown(() {
    libraries.dispose();
    root.deleteSync(recursive: true);
  });

  void listAll() {
    final info = Directory('${root.path}/var/lib/dpkg/info')
      ..createSync(recursive: true);
    for (final (i, package) in WindowLibraries.packages.indexed) {
      // Some packages are listed for an architecture, a name Windows
      // can't hold.
      final arch = i.isEven && !Platform.isWindows ? ':arm64' : '';
      File('${info.path}/$package$arch.list').createSync();
    }
  }

  test('is missing until dpkg lists every package', () {
    libraries.check();
    expect(libraries.state, WindowLibrariesState.missing);
    listAll();
    File('${root.path}/var/lib/dpkg/info/libgtk-4-1.list').deleteSync();
    libraries.check();
    expect(libraries.state, WindowLibrariesState.missing);
    listAll();
    libraries.check();
    expect(libraries.state, WindowLibrariesState.installed);
  });

  test('installs with apt in Debian, and shows what it prints', () async {
    final installing = libraries.install();
    expect(libraries.state, WindowLibrariesState.installing);
    expect(debian.runs.single, (WindowLibraries.command, '/root'));
    expect(WindowLibraries.command, contains('apt-get update && '));
    expect(WindowLibraries.command, contains('libgtk-3-0t64'));
    debian.held!.lines.add((
      text: 'Unpacking libgtk-4-1 ...',
      error: false,
      partial: false,
    ));
    await Future<void>.delayed(Duration.zero);
    expect(libraries.activity, 'Unpacking libgtk-4-1 ...');
    listAll();
    debian.held!.end(0);
    await installing;
    expect(libraries.state, WindowLibrariesState.installed);
  });

  test('a failure keeps apt\'s last lines, and cancelling goes back', () async {
    var installing = libraries.install();
    for (var i = 0; i < 12; i++) {
      debian.held!.lines.add((text: 'line $i', error: false, partial: false));
    }
    debian.held!.lines.add((
      text: 'E: Unable to locate package',
      error: true,
      partial: false,
    ));
    debian.held!.end(100);
    await installing;
    expect(libraries.state, WindowLibrariesState.failed);
    final details = libraries.details.split('\n');
    expect(details, hasLength(8));
    expect(details.last, 'E: Unable to locate package');

    installing = libraries.install();
    libraries.cancel();
    await installing;
    expect(libraries.state, WindowLibrariesState.missing);
    expect(libraries.details, isEmpty);
  });
}
