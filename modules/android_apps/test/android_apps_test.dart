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
      'alone': false,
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
    // It starts to open, and the window closes before it has.
    await Future<void>.value();
    controller.close(id);
    await t.pump();
    expect(helper.take(), ['open', 'close']);
  });

  group('an app that wants another shape', () {
    /// Lays [window] out in its frame, 20 wider and 40 higher than the app.
    Future<Size> layOut(WidgetTester t, DesktopWindow window) async {
      final content = Size(window.bounds.width - 20, window.bounds.height - 40);
      window.surface!.resize(content, 1, finalSize: true);
      await t.pump();
      return content;
    }

    Future<DesktopWindow> show(WidgetTester t, Size size) async {
      await start();
      final id = controller.open(const AppId('android:$clock'))!;
      await t.pump();
      controller.fit(id, size);
      final window = controller.getWindow(id)!;
      await layOut(t, window);
      window.surface!.setActivity(visible: true, focused: true);
      return window;
    }

    Future<void> wants(WidgetTester t, String shape) async {
      await helper.tell('wants', {'display': 7, 'shape': shape});
      await t.pump();
    }

    Size size(DesktopWindow w) => Size(w.bounds.width, w.bounds.height);

    testWidgets('gets it, and the window goes back after', (t) async {
      final window = await show(t, const Size(320, 540));
      await wants(t, 'tall');
      expect(size(window), const Size(320, 540), reason: 'it has it');
      helper.take();
      await wants(t, 'wide');
      expect(await layOut(t, window), const Size(500, 300));
      expect(helper.calls.single.arguments, {
        'display': 7,
        'width': 500,
        'height': 300,
        'density': 160,
      });
      await wants(t, 'any');
      expect(size(window), const Size(320, 540));
      await layOut(t, window);

      // Made bigger meanwhile, it goes back bigger.
      await wants(t, 'wide');
      await layOut(t, window);
      controller.fit(window.id, const Size(540, 380));
      await layOut(t, window);
      await wants(t, 'any');
      expect(await layOut(t, window), const Size(340, 520));
    });

    testWidgets('gets a smaller window where there is no room, and its own '
        'size back', (t) async {
      final window = await show(t, const Size(620, 440));
      controller.move(window.id, const Offset(0, -500));
      final before = window.bounds;
      await wants(t, 'tall');
      final content = await layOut(t, window);
      final room = controller.workArea.height - 40;
      expect(room, lessThan(600));
      expect(content.height, room);
      expect(content.width, closeTo(room * 400 / 600, .01));
      await wants(t, 'any');
      expect(window.bounds, before, reason: 'and in its own place');
    });

    testWidgets('may say so while it opens', (t) async {
      await start();
      final id = controller.open(const AppId('android:$clock'))!;
      await t.pump();
      final window = controller.getWindow(id)!;
      final wide = window.bounds.width > window.bounds.height;
      await wants(t, wide ? 'tall' : 'wide');
      await layOut(t, window);
      expect(window.bounds.width > window.bounds.height, isNot(wide));
    });

    testWidgets('leaves a maximized window as it is', (t) async {
      final window = await show(t, const Size(320, 540));
      controller.maximize(window.id);
      await layOut(t, window);
      await wants(t, 'tall');
      expect(window.placement, Placement.maximized);
    });

    testWidgets('leaves the shape the person gave the window since', (t) async {
      final window = await show(t, const Size(620, 340));
      await wants(t, 'tall');
      await layOut(t, window);
      controller.fit(window.id, const Size(620, 340));
      await layOut(t, window);
      await wants(t, 'any');
      expect(size(window), const Size(620, 340));
    });
  });
}
