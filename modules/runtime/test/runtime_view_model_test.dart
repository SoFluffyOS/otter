import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/debian/package_index.dart';

import 'fake_runtime.dart';

/// An installer whose every step the test lets through.
class FakeInstaller implements LinuxInstaller {
  DebianInfo? info;
  Completer<DebianPlan>? planning;
  Completer<DebianInfo>? installing;
  void Function(InstallProgress)? progress;
  InstallCancel? cancel;
  Object? removeError;
  int removed = 0;

  static final sample = DebianPlan(
    suite: 'trixie',
    architecture: 'arm64',
    packages: [
      for (final name in ['apt', 'dpkg'])
        DebianPackage(
          name: name,
          version: '1',
          filename: 'pool/$name.deb',
          size: 16000000,
          sha256: 'aa',
          installedKiB: 50000,
        ),
    ],
  );

  static final done = DebianInfo(
    suite: 'trixie',
    architecture: 'arm64',
    installedAt: DateTime(2026, 12, 18),
    packages: 2,
    installedBytes: 100 << 20,
  );

  @override
  String get source => 'deb.debian.org';

  @override
  List<String> get nameservers => const ['8.8.8.8', '8.8.4.4'];

  @override
  Future<DebianInfo?> installed() async => info;

  @override
  Future<DebianPlan> plan({InstallCancel? cancel}) {
    this.cancel = cancel;
    final planning = this.planning = Completer<DebianPlan>();
    cancel?.addHook(() {
      if (!planning.isCompleted) {
        planning.completeError(const InstallCancelled());
      }
    });
    return planning.future;
  }

  @override
  Future<DebianInfo> install(
    DebianPlan plan, {
    void Function(InstallProgress progress)? onProgress,
    InstallCancel? cancel,
  }) {
    this.cancel = cancel;
    progress = onProgress;
    final installing = this.installing = Completer<DebianInfo>();
    cancel?.addHook(() {
      if (!installing.isCompleted) {
        installing.completeError(const InstallCancelled());
      }
    });
    return installing.future.then((value) => info = value);
  }

  @override
  Future<void> remove() async {
    removed++;
    if (removeError case final error?) throw error;
    info = null;
  }

  @override
  void close() {}
}

class FakeMicrophone implements MicrophoneAccess {
  bool allowed = true;
  int asked = 0, opened = 0;

  @override
  Future<bool> ask() async {
    asked += 1;
    return allowed;
  }

  @override
  Future<void> openSettings() async => opened += 1;
}

void main() {
  late FakeInstaller installer;
  late MemoryRuntimePreferences preferences;
  late FakeRuntime native;
  late FakeRuntime debian;
  late FakeMicrophone microphone;
  late RuntimeViewModel model;

  RuntimeViewModel build() => RuntimeViewModel(
    native: native,
    debian: debian,
    installer: installer,
    preferences: preferences,
    microphone: microphone,
  );

  setUp(() {
    installer = FakeInstaller();
    preferences = MemoryRuntimePreferences();
    native = FakeRuntime();
    debian = FakeRuntime();
    microphone = FakeMicrophone();
    model = build();
  });

  tearDown(() => model.dispose());

  Future<void> installDebian() async {
    final preparing = model.prepare();
    installer.planning!.complete(FakeInstaller.sample);
    await preparing;
    final installing = model.install();
    installer.installing!.complete(FakeInstaller.done);
    await installing;
  }

  test('a Terminal that opens with Otter waits to know that Debian is '
      'there', () async {
    installer.info = FakeInstaller.done;
    final loading = model.load();
    final terminal = TerminalViewModel(model);
    addTearDown(terminal.dispose);
    final starting = terminal.start();
    await loading;
    await pumpEventQueue();
    expect(native.sessions, isEmpty);
    expect(debian.sessions, hasLength(1));
    expect(terminal.runtime, same(debian));
    debian.session.busy = true;
    expect(terminal.busy, isTrue);
    debian.session.end(0);
    await starting;
    expect(terminal.busy, isFalse);
  });

  test('the device tools serve until Debian is installed', () async {
    await model.load();
    expect(model.status, isA<DebianAbsent>());
    expect(model.selected, same(native));
    expect(TerminalViewModel(model).runtime, same(native));
  });

  test(
    'installing shows the sizes first, then progress, then Debian',
    () async {
      await model.load();
      final statuses = <DebianStatus>[];
      model.addListener(() => statuses.add(model.status));
      final preparing = model.prepare();
      expect(model.status, isA<DebianPlanning>());
      installer.planning!.complete(FakeInstaller.sample);
      await preparing;
      final absent = model.status as DebianAbsent;
      expect(absent.plan!.downloadBytes, 32000000);

      final installing = model.install();
      installer.progress!((
        step: InstallStep.unpack,
        fraction: .5,
        activity: InstallActivity.unpacking,
        subject: 'dpkg',
      ));
      final shown = model.status as DebianInstalling;
      expect(shown.progress.activity, InstallActivity.unpacking);
      expect(shown.progress.subject, 'dpkg');
      installer.installing!.complete(FakeInstaller.done);
      await installing;
      expect(model.status, isA<DebianInstalled>());
      expect(model.selected, same(debian));
      expect(statuses.whereType<DebianInstalling>(), hasLength(2));

      // A new Terminal takes Debian; one opened before keeps its runtime.
      expect(TerminalViewModel(model).runtime, same(debian));
    },
  );

  test('the Terminal choice is kept', () async {
    installer.info = FakeInstaller.done;
    await model.load();
    expect(model.selected, same(debian));
    await model.setUseDebian(false);
    expect(model.selected, same(native));
    expect(jsonDecode(preferences.snapshot!), {'terminal': 'native'});
    final again = build();
    addTearDown(again.dispose);
    await again.load();
    expect(again.useDebian, isFalse);
    expect(again.selected, same(native));
  });

  test('sharp X11 programs are off until chosen, and stay chosen', () async {
    await model.load();
    expect(model.sharpX11, isFalse);
    await model.setSharpX11(true);
    final again = build();
    addTearDown(again.dispose);
    await again.load();
    expect(again.sharpX11, isTrue);
  });

  test('the graphics chip is off until chosen, and stays chosen', () async {
    await model.load();
    expect(model.useGraphics, isFalse);
    await model.setUseGraphics(true);
    final again = build();
    addTearDown(again.dispose);
    await again.load();
    expect(again.useGraphics, isTrue);
  });

  test('Chromium keeps its sandbox until chosen', () async {
    await model.load();
    expect(model.sandboxOff, isFalse);
    await model.setSandboxOff(true);
    final again = build();
    addTearDown(again.dispose);
    await again.load();
    expect(again.sandboxOff, isTrue);
  });

  test('programs hear the microphone once Android allows it', () async {
    await model.load();
    expect(model.useMicrophone, isFalse);
    expect(microphone.asked, 0);

    microphone.allowed = false;
    await model.setUseMicrophone(true);
    expect(model.useMicrophone, isFalse);
    expect(model.microphoneRefused, isTrue);

    microphone.allowed = true;
    await model.setUseMicrophone(true);
    expect(model.useMicrophone, isTrue);
    expect(model.microphoneRefused, isFalse);
    final again = build();
    addTearDown(again.dispose);
    await again.load();
    expect(again.useMicrophone, isTrue);

    // Allowed only once, and refused the next time.
    microphone.allowed = false;
    await again.setUseMicrophone(true);
    expect(again.useMicrophone, isFalse);
    expect(preferences.snapshot, isNot(contains('microphone')));
  });

  test('a failed install is explained and can be dismissed', () async {
    await model.load();
    final preparing = model.prepare();
    installer.planning!.complete(FakeInstaller.sample);
    await preparing;
    final installing = model.install();
    installer.installing!.completeError(
      const InstallFailed(
        InstallProblem.setup,
        subject: '42',
        details: 'dpkg: error',
      ),
    );
    await installing;
    final failed = model.status as DebianFailed;
    expect(failed.message, 'Setting up Debian failed (exit code 42).');
    expect(failed.details, 'dpkg: error');
    expect(failed.removing, isFalse);
    expect(model.selected, same(native));
    model.dismiss();
    expect(model.status, isA<DebianAbsent>());
  });

  test('a failed size check keeps the system\'s reason', () async {
    await model.load();
    final preparing = model.prepare();
    installer.planning!.completeError(
      const InstallFailed(
        InstallProblem.unreachable,
        details: 'No address associated with hostname',
      ),
    );
    await preparing;
    final failed = model.status as DebianFailed;
    expect(
      failed.message,
      'Debian\'s servers couldn\'t be reached. Check the connection and try '
      'again.',
    );
    expect(failed.details, 'No address associated with hostname');
  });

  test('cancelling while installing goes back to the sizes', () async {
    await model.load();
    final preparing = model.prepare();
    installer.planning!.complete(FakeInstaller.sample);
    await preparing;
    final installing = model.install();
    model.cancel();
    await installing;
    expect(installer.cancel!.isCancelled, isTrue);
    expect((model.status as DebianAbsent).plan, isNotNull);
  });

  test('cancelling the size check goes back to the start', () async {
    await model.load();
    final preparing = model.prepare();
    model.cancel();
    await preparing;
    expect((model.status as DebianAbsent).plan, isNull);
  });

  test('removing goes back to the device tools, and a failure can be '
      'retried', () async {
    await installDebian();
    installer.removeError = Exception('busy');
    await model.remove();
    final failed = model.status as DebianFailed;
    expect(failed.removing, isTrue);
    model.dismiss();
    expect(model.status, same(failed), reason: 'leftovers stay visible');
    installer.removeError = null;
    await model.remove();
    expect(model.status, isA<DebianAbsent>());
    expect(installer.removed, 2);
    expect(model.selected, same(native));
  });

  group('the Linux page', () {
    Future<void> open(WidgetTester t) async {
      t.view.physicalSize = const Size(1000, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: runtimeL10nDelegates,
          home: DesktopSettings(
            controller: DesktopController(_NoApps()),
            preferences: DesktopPreferences(),
            sections: [linuxSettingsSection(model)],
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Linux'));
      await t.pumpAndSettle();
    }

    testWidgets('updates Debian, which stays while apt works in it', (t) async {
      await installDebian();
      await open(t);
      await t.ensureVisible(find.text('Update Debian'));
      await t.tap(find.text('Update Debian'));
      await t.pump();
      expect(find.text('Downloading updates…'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await t.tap(find.text('Remove Debian'));
      await t.pump();
      expect(find.text('Remove Debian?'), findsNothing);
      expect(linuxNotice(model)?.title, 'Updating Debian');
      await model.remove();
      expect(model.installed, isTrue);

      void say(String text) =>
          debian.held!.lines.add((text: text, error: false, partial: false));
      say('7 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.');
      say('otter: downloaded');
      await t.pump();
      await t.pump();
      expect(find.text('Installing updates…'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);
      debian.held!.end(0);
      await t.pumpAndSettle();
      expect(find.textContaining('Updated 7 packages.'), findsOneWidget);
      expect(linuxNotice(model), isNull);
    });

    testWidgets('the switch for the graphics chip says when it fails', (
      t,
    ) async {
      final root = Directory.systemTemp.createTempSync('otter_root');
      final libraries = WindowLibraries(debian: debian, root: root.path);
      final graphics = GraphicsServer(
        executable: '${root.path}/missing',
        root: root.path,
      );
      model.dispose();
      model = RuntimeViewModel(
        native: native,
        debian: debian,
        installer: installer,
        graphics: graphics,
      );
      addTearDown(() {
        libraries.dispose();
        root.deleteSync(recursive: true);
      });
      final controller = DesktopController(_NoApps());
      addTearDown(controller.dispose);
      await installDebian();
      t.view.physicalSize = const Size(1000, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: runtimeL10nDelegates,
          home: DesktopSettings(
            controller: controller,
            preferences: DesktopPreferences(),
            sections: [linuxSettingsSection(model, windows: libraries)],
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Linux'));
      await t.pumpAndSettle();
      await t.tap(find.text('3D on the graphics chip'));
      await t.pump();
      expect(model.useGraphics, isTrue);
      expect(find.textContaining('several times faster'), findsOneWidget);

      await t.runAsync(() async {
        graphics.setWanted(true);
        while (graphics.state != GraphicsState.failed) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      await t.pump();
      expect(find.textContaining('several times faster'), findsNothing);
      expect(find.textContaining("couldn't use this device's"), findsOneWidget);
    });

    testWidgets('offers the libraries for programs with windows once '
        'Debian is installed', (t) async {
      final root = Directory.systemTemp.createTempSync('otter_root');
      final libraries = WindowLibraries(debian: debian, root: root.path)
        ..check();
      addTearDown(() {
        libraries.dispose();
        root.deleteSync(recursive: true);
      });
      t.view.physicalSize = const Size(1000, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var opened = 0;
      final limit = ProcessLimit(
        read: () async => true,
        count: () async => 1,
        openOptions: () async => opened += 1,
      );
      addTearDown(limit.dispose);
      await limit.check();
      final controller = DesktopController(_NoApps());
      addTearDown(controller.dispose);
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: runtimeL10nDelegates,
          home: DesktopSettings(
            controller: controller,
            preferences: DesktopPreferences(),
            sections: [
              linuxSettingsSection(model, windows: libraries, limit: limit),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Linux'));
      await t.pumpAndSettle();
      expect(find.text('Programs with windows'), findsNothing);
      expect(find.text('Android\'s limit on programs'), findsNothing);

      await installDebian();
      await t.pumpAndSettle();
      expect(find.text('Programs with windows'), findsOneWidget);
      await t.tap(find.text('Sharp X11 programs'));
      await t.pump();
      expect(model.sharpX11, isTrue);
      microphone.allowed = false;
      await t.ensureVisible(find.text('Microphone for Linux programs'));
      await t.pumpAndSettle();
      expect(find.textContaining('Android asks you first'), findsOneWidget);
      await t.tap(find.text('Microphone for Linux programs'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Open Android\'s settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Open Android\'s settings'));
      expect(microphone.opened, 1);
      microphone.allowed = true;
      await t.ensureVisible(find.text('Microphone for Linux programs'));
      await t.pumpAndSettle();
      await t.tap(find.text('Microphone for Linux programs'));
      await t.pumpAndSettle();
      expect(model.useMicrophone, isTrue);
      expect(find.text('Open Android\'s settings'), findsNothing);
      await t.ensureVisible(find.text('Chromium without its sandbox'));
      await t.pumpAndSettle();
      await t.tap(find.text('Chromium without its sandbox'));
      await t.pump();
      expect(model.sandboxOff, isTrue);
      await t.ensureVisible(find.text('Open Developer options'));
      await t.pumpAndSettle();
      expect(find.textContaining('32 extra processes'), findsOneWidget);
      await t.tap(find.text('Open Developer options'));
      expect(opened, 1);
      await t.ensureVisible(find.text('Install libraries'));
      await t.pumpAndSettle();
      // Only where Otter ships the server.
      expect(find.text('3D on the graphics chip'), findsNothing);
      await t.tap(find.text('Install libraries'));
      await t.pump();
      expect(find.text('Installing libraries…'), findsOneWidget);
      debian.held!.end(100);
      await t.pumpAndSettle();
      expect(
        find.text("The libraries weren't installed. apt said:"),
        findsOneWidget,
      );
      await t.ensureVisible(find.text('Try again'));
      await t.pumpAndSettle();
      await t.tap(find.text('Try again'));
      await t.pump();
      final info = Directory('${root.path}/var/lib/dpkg/info')
        ..createSync(recursive: true);
      for (final package in WindowLibraries.packages) {
        File('${info.path}/$package.list').createSync();
      }
      debian.held!.end(0);
      await t.pumpAndSettle();
      expect(find.textContaining('Libraries installed.'), findsOneWidget);
    });

    testWidgets('checks the size, installs and offers the choice', (t) async {
      await model.load();
      await open(t);
      expect(find.text('Terminal uses'), findsNothing);
      expect(find.textContaining('8.8.8.8, 8.8.4.4'), findsOneWidget);
      await t.tap(find.text('Check download size'));
      await t.pump();
      expect(find.textContaining('package list'), findsOneWidget);
      installer.planning!.complete(FakeInstaller.sample);
      await t.pumpAndSettle();
      expect(
        find.text(
          '2 packages: 32 MB to download, about 102 MB on this device.',
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Install Debian'));
      await t.pump();
      installer.progress!((
        step: InstallStep.download,
        fraction: .25,
        activity: InstallActivity.downloading,
        subject: 'apt',
      ));
      await t.pump();
      expect(find.text('Downloading, 25 %'), findsOneWidget);
      expect(find.text('Downloading apt'), findsOneWidget);
      installer.installing!.complete(FakeInstaller.done);
      await t.pumpAndSettle();
      expect(find.textContaining('installed Dec 18, 2026'), findsOneWidget);
      expect(find.text('Terminal uses'), findsOneWidget);
      await t.tap(find.text('test tools'));
      await t.pumpAndSettle();
      expect(model.useDebian, isFalse);
    });

    testWidgets('Debian has the folders that are switched on', (t) async {
      installer.info = FakeInstaller.done;
      var asked = 0;
      var folders = HostFolders([
        for (final name in ['Download', 'Music'])
          HostFolder(
            path: '/phone/$name',
            name: name,
            labelOf: () => 'My $name',
            icon: const IconData(0),
          ),
      ], allowAccess: () async => asked++);
      RuntimeViewModel create() => RuntimeViewModel(
        native: native,
        debian: debian,
        installer: installer,
        preferences: preferences,
        hostFolders: () => folders,
      );
      model = create();
      await model.load();
      await open(t);
      expect(model.shared, isEmpty, reason: 'nothing before one says so');
      await t.ensureVisible(find.text('Allow access'));
      await t.tap(find.text('Allow access'));
      expect(asked, 1);
      await t.ensureVisible(find.text('My Music'));
      await t.pumpAndSettle();
      await t.tap(find.text('My Music'));
      await t.pumpAndSettle();
      expect(model.shared.single.path, '/phone/Music');

      // It stays, beside the other choice.
      await model.setUseDebian(false);
      final again = create();
      await again.load();
      expect(again.shared.single.path, '/phone/Music');
      expect(again.useDebian, isFalse);
      // A card that is out keeps its switch for later.
      final all = folders;
      folders = HostFolders.none;
      expect(again.shared, isEmpty);
      folders = all;
      await again.setShared(all.folders.last, shared: false);
      expect(again.shared, isEmpty);
      again.dispose();
    });

    testWidgets('remove asks first', (t) async {
      installer.info = FakeInstaller.done;
      await model.load();
      await open(t);
      await t.tap(find.text('Remove Debian'));
      await t.pumpAndSettle();
      expect(find.text('Remove Debian?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(installer.removed, 0);
      await t.tap(find.text('Remove Debian'));
      await t.pumpAndSettle();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(installer.removed, 1);
      expect(find.text('Check download size'), findsOneWidget);
    });

    testWidgets('speaks the language on screen', (t) async {
      await model.load();
      t.view.physicalSize = const Size(1000, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        DesktopApp(
          language: 'vi',
          localizationsDelegates: runtimeL10nDelegates,
          home: DesktopSettings(
            controller: DesktopController(_NoApps()),
            preferences: DesktopPreferences(),
            sections: [linuxSettingsSection(model)],
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Linux'));
      await t.pumpAndSettle();
      await t.tap(find.text('Xem dung lượng tải về'));
      await t.pump();
      installer.planning!.complete(FakeInstaller.sample);
      await t.pumpAndSettle();
      expect(
        find.text(
          '2 gói: tải về 32 MB, chiếm khoảng 102 MB trên thiết bị này.',
        ),
        findsOneWidget,
      );
      // Later tests read strings in English again.
      await t.pumpWidget(const DesktopApp(home: SizedBox()));
    });
  });
}

class _NoApps implements ApplicationProvider {
  @override
  Iterable<Application> get applications => const [];

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async =>
      WindowSurface(const SizedBox());
}
