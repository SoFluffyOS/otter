import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:wayland_server/wayland_server.dart';

/// A folder of the phone.
class _Folder extends FileSource {
  static const _names = ['Letter.odt', 'Setup.exe', 'Shore.png', 'Todo.txt'];

  @override
  SourceId get id => const SourceId('phone');

  @override
  String get label => 'Phone';

  @override
  SourceKind get kind => SourceKind.device;

  @override
  Set<FileCapability> get capabilities => const {FileCapability.browse};

  @override
  ResourceId get root => const ResourceId('/phone');

  @override
  Future<FileEntry> stat(ResourceId id) async =>
      FileEntry(id: id, name: id.value.split('/').last, folder: id == root);

  @override
  Future<List<FileEntry>> list(ResourceId folder) => Future.wait([
    for (final name in _names) stat(ResourceId('/phone/$name')),
  ]);

  @override
  Future<List<FileEntry>> ancestors(ResourceId id) async => [
    await stat(root),
    if (id != root) await stat(id),
  ];

  @override
  String? pathOf(ResourceId id) => id.value;
}

/// An engine that only hears what it is to run.
class _Engine implements WindowsEngine {
  @override
  Future<WindowsRun> start({
    required int width,
    required int height,
    required int dpi,
  }) async => throw const FormatException('no Windows here');
}

/// A phone with an app for pictures.
class _Files implements PlatformFiles {
  final opened = <String>[];

  @override
  final List<FileSource> sources = [_Folder()];

  @override
  Future<bool> open(FileRef file) async {
    if (!file.entry.name.endsWith('.png')) return false;
    opened.add(file.entry.name);
    return true;
  }

  @override
  Future<void> recheck() async {}

  @override
  String get notes => '';

  @override
  HostFolders get folders => const HostFolders([]);

  @override
  List<WindowsDrive> get drives => const [];

  @override
  void attach(FileWorkspace workspace) {}
}

void main() {
  late _Files files;
  late List<String> started;

  /// Otter with Files open, and two Linux programs.
  Future<void> mount(WidgetTester t, {bool? windows}) async {
    files = _Files();
    started = [];
    final server = WaylandServer();
    final compositor = LinuxCompositor(server)
      ..pathFor = (path) => path.replaceFirst('/phone', '/root/Shared');
    final programs = LinuxPrograms(
      '/nowhere',
      entries: const [
        DesktopEntry(
          id: 'writer',
          name: 'Writer',
          command: 'writer',
          types: ['x/odt', 'text/plain'],
        ),
        DesktopEntry(
          id: 'paint',
          name: 'Paint',
          command: 'paint',
          types: ['x/png'],
        ),
      ],
      types: const FileTypes(
        endings: {
          'odt': ['x/odt'],
          'png': ['x/png'],
          'txt': ['text/plain'],
        },
      ),
      start: (command) {
        started.add(command);
        return Completer<int>().future;
      },
    );
    final apps = LinuxApps(compositor, programs: programs);
    addTearDown(() {
      apps.dispose();
      programs.dispose();
      server.close();
      compositor.dispose();
    });
    WindowsApps? windowsApps;
    if (windows != null) {
      final session = WindowsSession(_Engine());
      windowsApps = WindowsApps(
        session,
        installed: () => windows,
        drives: WindowsDrives(() => const [WindowsDrive('/phone', 'Phone')]),
      );
      addTearDown(windowsApps.dispose);
      addTearDown(session.dispose);
    }
    await t.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(
        storage: DesktopStorage.temporary(),
        files: files,
        linuxApps: apps,
        windowsApps: windowsApps,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t, String name) async {
    await t.tap(find.text(name), kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text(name), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
  }

  testWidgets('a file opens with an app of the phone, and lists the Linux '
      'programs for it', (t) async {
    await mount(t);
    await open(t, 'Shore.png');
    expect(files.opened, ['Shore.png']);
    expect(started, isEmpty);

    await t.tap(
      find.text('Shore.png'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Open with'));
    await t.pumpAndSettle();
    expect(find.text('Writer'), findsNothing);
    await t.tap(find.text('Paint'));
    await t.pumpAndSettle();
    expect(started, ["paint '/root/Shared/Shore.png'"]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a file no app of the phone opens goes to a Linux '
      'program', (t) async {
    await mount(t);
    await open(t, 'Letter.odt');
    expect(files.opened, isEmpty);
    expect(started, ["writer '/root/Shared/Letter.odt'"]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Otter shows text itself', (t) async {
    await mount(t);
    await open(t, 'Todo.txt');
    expect(started, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a Windows program runs in Windows, or leads to where to '
      'install it', (t) async {
    await mount(t, windows: true);
    await open(t, 'Setup.exe');
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(files.opened, isEmpty);
    expect(find.textContaining('Windows stopped'), findsOneWidget);
    await t.pumpWidget(const SizedBox());

    await mount(t, windows: false);
    await open(t, 'Setup.exe');
    expect(find.textContaining('Windows stopped'), findsNothing);
    expect(find.byType(DesktopSettings), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('any file can go to Windows', (t) async {
    await mount(t, windows: true);
    await t.tap(
      find.text('Letter.odt'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Open with'));
    await t.pumpAndSettle();
    expect(find.text('Writer'), findsOneWidget);
    await t.tap(find.text('Windows'));
    await t.pumpAndSettle();
    expect(find.textContaining('Windows stopped'), findsOneWidget);
    expect(started, isEmpty);
    await t.pumpWidget(const SizedBox());
  });
}
