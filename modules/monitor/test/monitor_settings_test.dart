import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_display/testing.dart';
import 'package:otter_monitor/otter_monitor.dart';

void main() {
  late FakeDisplayService phone;
  late FakeDisplayService screen;
  late MemoryMonitorPreferences preferences;
  late MonitorViewModel monitor;
  late RemoteMonitorSettings remote;

  setUp(() async {
    phone = FakeDisplayService();
    screen = FakeDisplayService(engine: EngineRole.monitor);
    FakeDisplayService.link(phone, screen);
    preferences = MemoryMonitorPreferences();
    monitor = MonitorViewModel(phone, preferences);
    phone.attach(FakeDisplayService.monitor());
    await monitor.start();
    remote = RemoteMonitorSettings(preferences, MonitorLink(screen));
  });

  tearDown(() {
    remote.dispose();
    monitor.dispose();
  });

  test('the monitor and the phone keep the same settings', () async {
    expect(monitor.showing, isTrue);
    await remote.updateSettings(const MonitorSettings(speed: 2));
    await pumpEventQueue();
    expect(monitor.settings.speed, 2, reason: 'the phone read them again');

    await monitor.updateSettings(
      monitor.settings.copyWith(naturalScroll: false),
    );
    await pumpEventQueue();
    expect(remote.settings.naturalScroll, isFalse);
    expect(remote.settings.speed, 2);
  });

  testWidgets('the Monitor page changes and resets the settings', (t) async {
    await t.pumpWidget(
      DesktopApp(
        home: DesktopSettings(
          controller: DesktopController(_NoApps()),
          preferences: DesktopPreferences(),
          sections: [monitorSettingsSection(remote)],
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Monitor'));
    await t.pumpAndSettle();
    await t.tap(find.text('Fast'));
    await t.pumpAndSettle();
    expect(remote.settings.speed, 1.5);
    await t.tap(find.text('Tap to click'));
    await t.pumpAndSettle();
    expect(remote.settings.tapToClick, isFalse);
    expect(MonitorSettings.decode(preferences.snapshot).tapToClick, isFalse);

    await t.tap(find.bySemanticsLabel('Reset Touchpad speed to default'));
    await t.pumpAndSettle();
    expect(remote.settings.speed, 1);
    expect(remote.settings.tapToClick, isFalse);
  });

  testWidgets('without tap to click, buttons under the touchpad click', (
    t,
  ) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await monitor.updateSettings(monitor.settings.copyWith(tapToClick: false));
    await t.pumpWidget(DesktopApp(home: TouchpadPage(monitor: monitor)));
    await t.pump();
    screen.sent.clear();
    final click = find.bySemanticsLabel('Click');
    final gesture = await t.startGesture(t.getCenter(click));
    await t.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await t.pump(const Duration(milliseconds: 20));
    final told = phone.sent.map(MonitorMessage.decode).toList();
    expect(
      told.whereType<ButtonPressed>().single.button,
      PointerButton.primary,
    );
    expect(
      told.whereType<ButtonReleased>().single.button,
      PointerButton.primary,
    );
    expect(find.text('Right-click'), findsOneWidget);
  });
}

class _NoApps implements ApplicationProvider {
  @override
  Iterable<Application> get applications => const [];

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async =>
      WindowSurface(const SizedBox());
}
