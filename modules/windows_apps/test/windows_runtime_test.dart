import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

import 'fakes.dart';

void main() {
  late Directory data;
  late WindowsFolders folders;
  late FakeEngine engine;
  late WindowsSession session;
  late HttpServer server;
  late WindowsRuntimeInstall runtime;
  final installer = utf8.encode('Microsoft\'s installer');
  var served = 0;

  /// What the server gives, and what the installer is expected to be.
  late List<int> body;

  setUp(() async {
    // A test may not reach the network, but its own server it may.
    HttpOverrides.global = null;
    data = Directory.systemTemp.createTempSync('otter-runtime');
    folders = WindowsFolders(data.path);
    Directory('${folders.root}/Windows/System32').createSync(recursive: true);
    engine = FakeEngine();
    session = WindowsSession(engine);
    served = 0;
    body = installer;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      served++;
      request.response
        ..contentLength = body.length
        ..add(body);
      unawaited(request.response.close());
    });
    runtime = WindowsRuntimeInstall(
      folders,
      session,
      pause: Duration.zero,
      look: const Duration(milliseconds: 5),
      source: (runtime) => (
        url: 'http://127.0.0.1:${server.port}/${runtime.name}.exe',
        size: installer.length,
        sha256: '${sha256.convert(installer)}',
      ),
    );
  });

  tearDown(() async {
    runtime.dispose();
    session.dispose();
    await server.close(force: true);
    data.deleteSync(recursive: true);
  });

  final folder = 'ProgramData/Otter/runtime';

  /// Waits for the batch file to be started, then ends it with [code].
  Future<void> finish(int code) async {
    while (engine.runs.isEmpty ||
        !engine.run.desktop.lines.last.startsWith('r\tcmd.exe')) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    File('${folders.root}/$folder/result.txt').writeAsStringSync('$code\r\n');
  }

  test('knows the runtime\'s files', () {
    for (final file in [
      'VCRUNTIME140.dll',
      'vcruntime140_1.dll',
      'MSVCP140.dll',
      'mfc140u.dll',
    ]) {
      expect(WindowsRuntime.has(file), isTrue, reason: file);
    }
    for (final file in ['msvcr100.dll', 'helper.dll', 'vcruntime140.exe']) {
      expect(WindowsRuntime.has(file), isFalse, reason: file);
    }
    for (final runtime in WindowsRuntime.values) {
      final url = Uri.parse(runtime.url);
      expect(url.scheme, 'https');
      expect(url.host, 'download.visualstudio.microsoft.com');
      // Microsoft writes the file's sum into its address.
      expect(runtime.url.toLowerCase(), contains(runtime.sha256));
    }
  });

  test('downloads, checks and installs the runtime', () async {
    final seen = <Type>[];
    runtime.addListener(() => seen.add(runtime.status.runtimeType));
    final done = runtime.install(WindowsRuntime.wide);
    await finish(0);
    expect(await done, isTrue);
    expect(seen.toSet(), {RuntimeDownloading, RuntimeInstalling, RuntimeIdle});
    expect(
      engine.run.desktop.lines.last,
      'r\tcmd.exe\t/c\tC:\\ProgramData\\Otter\\runtime\\install.cmd',
    );
    expect(Directory('${folders.root}/$folder').existsSync(), isFalse);
  });

  test('says when Microsoft\'s installer fails, and tries again', () async {
    final first = runtime.install(WindowsRuntime.wide);
    await finish(1603);
    expect(await first, isFalse);
    final failure = (runtime.status as RuntimeFailed).failure;
    expect(failure.problem, WindowsProblem.runtime);
    expect(failure.details, '1603');
    final second = runtime.install(WindowsRuntime.wide);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    // It wants Windows to start again, which it does anyway some time.
    await finish(3010);
    expect(await second, isTrue);
  });

  test('another file than Microsoft\'s is never run', () async {
    body = List.filled(installer.length, 0x21);
    expect(await runtime.install(WindowsRuntime.wide), isFalse);
    expect(
      (runtime.status as RuntimeFailed).failure.problem,
      WindowsProblem.checksum,
    );
    expect(engine.runs, isEmpty);
    expect(served, 1);
  });

  test('a 32-bit program gets the runtime for those', () {
    expect(runtime.lacking('MSVCP140.dll'), WindowsRuntime.wide);
    File('${folders.root}/Windows/System32/msvcp140.dll').createSync();
    expect(runtime.lacking('MSVCP140.dll'), WindowsRuntime.narrow);
  });

  testWidgets('installs it from the window and starts the program again', (
    t,
  ) async {
    final fake = _FakeInstall(folders, session);
    final apps = WindowsApps(session, installed: () => true, runtime: fake);
    final controller = DesktopController(apps);
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
    final id = controller.open(WindowsApps.builtIn(BuiltInProgram.notepad))!;
    await t.pump();
    final surface = controller.getWindow(id)!.surface!
      ..resize(const Size(400, 300), 2)
      ..setActivity(visible: true, focused: true);
    await t.pump();
    Widget host(WindowSurface surface) => DesktopApp(
      home: WindowSurfaceScope(surface: surface, child: surface.content),
    );
    await t.pumpWidget(host(surface));
    engine.run.desktop
      ..say('s missing MSVCP140.dll\tnotepad.exe')
      // Nobody waits for this one: it was started in Windows.
      ..say('s missing VCRUNTIME140.dll\tTool.exe');
    await t.pump();
    expect(controller.windows, hasLength(2));
    expect(find.textContaining('from Microsoft (26 MB)'), findsOneWidget);

    await t.tap(find.text('Install'));
    fake.show(const RuntimeDownloading(12000000, 25635768));
    await t.pump();
    expect(find.text('12 MB of 26 MB'), findsOneWidget);
    await t.tap(find.text('Stop'));
    await t.pump();
    expect(find.textContaining('Notepad can\'t start'), findsOneWidget);

    await t.tap(find.text('Install'));
    fake.show(
      const RuntimeFailed(
        WindowsInstallFailed(WindowsProblem.runtime, details: '1603'),
      ),
    );
    await t.pump();
    expect(find.text('1603'), findsOneWidget);
    await t.tap(find.text('Try again'));
    fake.show(const RuntimeInstalling());
    await t.pump();
    expect(find.textContaining('This can take a minute'), findsOneWidget);
    fake.finish();
    await t.pump();
    expect(engine.run.desktop.lines.last, 'r\tnotepad.exe');
    expect(find.text('Starting Notepad…'), findsOneWidget);

    // Otter can't start the other one, so it says what to do.
    final other = controller.windows.firstWhere((w) => w.id != id);
    await t.pumpWidget(host(other.surface!));
    expect(find.textContaining('Start Tool.exe again.'), findsOneWidget);
    await session.stop();
    await t.pumpWidget(const SizedBox());
    controller.dispose();
    apps.dispose();
    fake.dispose();
  });
}

/// An install that goes as the test says.
class _FakeInstall extends WindowsRuntimeInstall {
  _FakeInstall(super.folders, super.session);

  @override
  RuntimeStatus status = const RuntimeIdle();
  Completer<bool>? _done;

  void show(RuntimeStatus value) {
    status = value;
    if (value is RuntimeFailed) _end(false);
    notifyListeners();
  }

  void _end(bool installed) {
    _done?.complete(installed);
    _done = null;
  }

  void finish() {
    show(const RuntimeIdle());
    _end(true);
  }

  @override
  void cancel() {
    if (_done == null) return;
    show(const RuntimeIdle());
    _end(false);
  }

  @override
  Future<bool> install(WindowsRuntime runtime) => (_done = Completer()).future;
}
