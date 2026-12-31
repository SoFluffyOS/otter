import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

import 'fakes.dart';

class _FakeInstaller implements WindowsInstaller {
  WindowsInfo? info;
  int bytes = 0;
  Object? failure;
  bool removed = false;

  /// Runs in the middle of an install.
  Future<void> Function(InstallCancel cancel)? during;

  @override
  WindowsImage get image => WindowsImage.english;

  @override
  Future<WindowsInfo?> installed() async => info;

  @override
  Future<int> downloaded() async => bytes;

  @override
  Future<WindowsInfo> install({
    required InstallCancel cancel,
    required void Function(WindowsProgress progress) onProgress,
  }) async {
    bytes = 3200000000;
    onProgress((
      step: WindowsStep.download,
      done: bytes,
      total: image.download,
    ));
    await during?.call(cancel);
    cancel.check();
    if (failure case final error?) throw error;
    return info = (build: '26300', installedAt: DateTime(2026, 12, 30));
  }

  @override
  Future<void> discard() async => bytes = 0;

  @override
  Future<void> remove() async {
    removed = true;
    info = null;
    bytes = 0;
  }
}

void main() {
  late _FakeInstaller installer;
  late WindowsSession session;
  late WindowsViewModel model;

  setUp(() {
    installer = _FakeInstaller();
    session = WindowsSession(FakeEngine());
    model = WindowsViewModel(installer, session);
    addTearDown(() {
      model.dispose();
      session.dispose();
    });
  });

  Future<void> show(
    WidgetTester t,
    WindowsViewModel model, {
    String language = 'en',
  }) => t.pumpWidget(
    DesktopApp(
      language: language,
      localizationsDelegates: windowsAppsL10nDelegates,
      home: ListenableBuilder(
        listenable: model,
        builder: (context, _) => Column(
          children: [
            for (final item in windowsSettingsSection(model).items())
              Builder(builder: item.builder),
          ],
        ),
      ),
    ),
  );

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is Button && w.label == label);

  testWidgets('installs, stops, goes on and removes', (t) async {
    t.view.physicalSize = const Size(2400, 3000);
    addTearDown(t.view.reset);
    await show(t, model);
    await model.load();
    await t.pump();
    // The person sees what it takes and whose terms apply before anything
    // is downloaded.
    expect(find.textContaining('4.5 GB'), findsOneWidget);
    expect(find.textContaining('6.9 GB'), findsOneWidget);
    expect(find.textContaining(WindowsImage.terms), findsNWidgets(2));

    installer.during = (cancel) async {
      await t.pump();
      expect(find.text('3.2 GB of 4.5 GB'), findsOneWidget);
      model.cancel();
    };
    await model.install();
    await t.pump();
    expect(
      find.text('3.2 GB of 4.5 GB is downloaded. Going on starts from there.'),
      findsOneWidget,
    );
    expect(button('Delete download'), findsOneWidget);

    installer
      ..during = null
      ..failure = const WindowsInstallFailed(
        WindowsProblem.space,
        needed: 11500000000,
        free: 9500000000,
      );
    await model.install();
    await t.pump();
    expect(find.textContaining('9.5 GB is free'), findsOneWidget);

    installer.failure = null;
    await model.install();
    await t.pump();
    expect(find.textContaining('build 26300'), findsOneWidget);
    expect(button('Stop Windows'), findsNothing);

    await session.open('notepad.exe');
    await t.pump();
    expect(button('Stop Windows'), findsOneWidget);
    await model.remove();
    expect(session.state, WindowsState.off, reason: 'before its files go');
    expect(installer.removed, isTrue);
    expect(model.status, isA<WindowsAbsent>());
  });

  testWidgets('a device that can\'t run it isn\'t offered it', (t) async {
    final unfit = WindowsViewModel(installer, session, fit: false);
    addTearDown(unfit.dispose);
    await unfit.load();
    await show(t, unfit);
    expect(find.textContaining('4 KB'), findsOneWidget);
    expect(find.byType(Button), findsNothing);
  });

  testWidgets('the page speaks the language on screen', (t) async {
    await show(t, model, language: 'vi');
    await t.pumpAndSettle();
    expect(button('Tải về và cài đặt'), findsOneWidget);
    expect(find.textContaining('4,5 GB'), findsOneWidget);
  });
}
