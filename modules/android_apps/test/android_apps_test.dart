import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_android_apps/otter_android_apps.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeHelper helper;
  late AndroidLink link;
  late AndroidApps apps;
  late DesktopController controller;

  Future<void> start({bool connected = true}) async {
    helper = FakeHelper(connected: connected);
    link = AndroidLink();
    apps = AndroidApps(link);
    controller = DesktopController(apps);
    apps.attach(controller);
    controller.viewport(const Size(800, 600));
    await link.start();
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      link.dispose();
    });
  }

  /// Opens the clock and lays its window out, two pixels to the point.
  Future<DesktopWindow> open(WidgetTester t) async {
    final id = controller.open(const AppId('android:$clock'))!;
    await t.pump();
    final window = controller.getWindow(id)!;
    window.surface!
      ..resize(const Size(400, 300), 2)
      ..setActivity(visible: true, focused: true);
    await t.pump();
    return window;
  }

  testWidgets('without the helper, apps open on the phone\'s screen', (
    t,
  ) async {
    await start(connected: false);
    expect([for (final app in apps.applications) app.title], ['Clock', 'maps']);
    helper.take();
    expect(controller.open(const AppId('android:$clock')), isNull);
    await t.pump();
    expect(controller.windows, isEmpty);
    expect(helper.calls.single.method, 'launch');
    expect(helper.calls.single.arguments, {'app': clock});

    // Removed from the phone meanwhile: it leaves the launcher.
    helper.installed.remove(clock);
    controller.open(const AppId('android:$clock'));
    await t.pump();
    expect([for (final app in apps.applications) app.title], ['maps']);
  });

  testWidgets('with the helper, they open in windows', (t) async {
    await start(connected: false);
    await helper.tell('connected', true);
    await t.pump();
    expect([for (final app in apps.applications) app.title], ['Clock', 'maps']);
    expect(apps.applications.every((a) => !a.pinnedByDefault), isTrue);
    expect(apps.applications.every((a) => a.source == 'Android'), isTrue);
    expect(apps.applications.every((a) => !a.restorable), isTrue);
    expect(AndroidApps.owns(apps.applications.first.id), isTrue);

    await open(t);
    expect(controller.windows, hasLength(1));
    expect(helper.take(), ['open']);

    await helper.tell('connected', false);
    await t.pump();
    controller.open(const AppId('android:$clock'));
    expect(helper.take(), ['launch']);
  });

  testWidgets('an app runs at the size of its window, and ends with it', (
    t,
  ) async {
    await start();
    helper.take();
    final window = await open(t);
    expect(helper.calls.single.arguments, {
      'app': clock,
      'width': 800,
      'height': 600,
      'density': 320,
    });

    helper.take();
    window.surface!.resize(const Size(500, 300), 2, finalSize: true);
    await t.pump();
    expect(helper.calls.single.arguments, {
      'display': 7,
      'width': 1000,
      'height': 600,
      'density': 320,
    });

    helper.take();
    controller.requestClose(window.id);
    await t.pump();
    expect(controller.windows, isEmpty);
    expect(helper.take(), ['close']);
  });

  testWidgets('opening an app again brings its window forward', (t) async {
    await start();
    await open(t);
    controller.open(const AppId('android:$clock'));
    await t.pump();
    expect(controller.windows, hasLength(1));
  });

  testWidgets('the window goes when the app closes by itself', (t) async {
    await start();
    await open(t);
    await helper.tell('ended', 99);
    expect(controller.windows, hasLength(1), reason: 'another app\'s');
    await helper.tell('ended', 7);
    await t.pump();
    expect(controller.windows, isEmpty);
  });

  testWidgets('an app that is slow to open doesn\'t outlive its window', (
    t,
  ) async {
    await start();
    final id = controller.open(const AppId('android:$clock'))!;
    await t.pump();
    helper.take();
    controller.getWindow(id)!.surface!.resize(const Size(400, 300), 2);
    controller.close(id);
    await t.pump();
    expect(helper.take(), ['open', 'close']);
  });
}
