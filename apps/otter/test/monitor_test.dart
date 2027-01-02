import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_display/testing.dart';
import 'package:otter_monitor/otter_monitor.dart';

void main() {
  const small = Size(412, 840), large = Size(1920, 1080);

  testWidgets('the desktop goes to a monitor and back with its windows, each '
      'to its place on that screen', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final displays = FakeDisplayService();
    final monitor = MonitorViewModel(displays, MemoryMonitorPreferences());
    addTearDown(monitor.dispose);
    final storage = DesktopStorage.temporary();

    /// The engine draws on the other screen from now on.
    Future<void> show(Size size) async {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
    }

    t.view.physicalSize = small;
    await t.pumpWidget(OtterApp(storage: storage, monitor: monitor));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'Half a thought');
    final model = t.widget<OtterDesktop>(find.byType(OtterDesktop)).model;
    final windows = model.controller;
    final note = windows.active!;
    final field = t.state(find.byType(EditableText));
    final onPhone = note.bounds;

    displays.attach(FakeDisplayService.monitor());
    await show(large);
    expect(find.byType(MonitorFrame), findsOneWidget);
    expect(find.text('Half a thought'), findsOneWidget);
    expect(t.state(find.byType(EditableText)), same(field));
    windows.move(note.id, const Offset(700, 120));
    await t.pumpAndSettle();
    final onMonitor = note.bounds;
    expect(onMonitor.x, greaterThan(500));
    final other = windows.open(DesktopViewModel.files)!;
    await t.pumpAndSettle();

    displays.remove(2);
    await show(small);
    expect(find.byType(MonitorFrame), findsNothing);
    expect(find.text("HDMI screen isn't connected anymore"), findsOneWidget);
    expect(find.text('Half a thought'), findsOneWidget);
    expect(note.bounds, onPhone);
    expect(windows.getWindow(other), isNotNull, reason: 'it came along');
    expect(
      windows.getWindow(other)!.bounds.width,
      lessThanOrEqualTo(small.width),
    );
    windows.close(other);

    displays.attach(FakeDisplayService.monitor());
    await show(large);
    expect(note.bounds, onMonitor);
    expect(windows.windows, [note], reason: 'closed on the phone');
  });

  testWidgets('a monitor can have a wallpaper of its own', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = large;
    addTearDown(t.view.reset);
    final displays = FakeDisplayService();
    final monitor = MonitorViewModel(displays, MemoryMonitorPreferences());
    addTearDown(monitor.dispose);
    await t.pumpWidget(
      OtterApp(storage: DesktopStorage.temporary(), monitor: monitor),
    );
    await t.pumpAndSettle();
    final prefs = t
        .widget<OtterDesktop>(find.byType(OtterDesktop))
        .model
        .preferences;
    final [first, second, third, ...] = prefs.wallpapers;
    prefs.wallpaper = first;

    displays.attach(FakeDisplayService.monitor());
    await t.pumpAndSettle();
    prefs.wallpaper = second;
    await monitor.updateSettings(monitor.settings.copyWith(ownWallpaper: true));
    prefs.wallpaper = third;
    await t.pumpAndSettle();

    displays.remove(2);
    await t.pumpAndSettle();
    expect(prefs.wallpaper, second, reason: 'chosen before, for both');

    displays.attach(FakeDisplayService.monitor());
    await t.pumpAndSettle();
    expect(prefs.wallpaper, third);
    await monitor.updateSettings(
      monitor.settings.copyWith(ownWallpaper: false),
    );
    expect(prefs.wallpaper, second);
    await t.pumpAndSettle();
  });

  testWidgets('beside the monitor, the phone is the touchpad and has a '
      'desktop behind it', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = small;
    addTearDown(t.view.reset);
    final displays = FakeDisplayService(
      engine: EngineRole.touchpad,
      monitors: [FakeDisplayService.monitor()],
      openOn: 2,
    );
    final monitor = MonitorViewModel(displays, MemoryMonitorPreferences());
    addTearDown(monitor.dispose);
    await t.pumpWidget(
      OtterApp(storage: DesktopStorage.temporary(), monitor: monitor),
    );
    await t.pumpAndSettle();
    expect(find.byType(MonitorFrame), findsNothing);
    expect(find.byType(TouchpadPage), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Use the phone'));
    await t.pumpAndSettle();
    expect(find.byType(TouchpadPage), findsNothing);
    expect(find.byType(OtterDesktop), findsOneWidget);
    expect(find.text('Otter is on HDMI screen'), findsOneWidget);
  });
}
