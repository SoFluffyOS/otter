import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_android_apps/otter_android_apps.dart';

import 'fakes.dart';

void main() {
  late FakeHelper helper;
  late AndroidLink link;
  late AppWindow window;
  late WindowSurface surface;

  /// Shows the clock in 200 by 150 points, two pixels each.
  Future<void> show(WidgetTester t, {bool opens = true}) async {
    helper = FakeHelper()..opens = opens;
    link = AndroidLink();
    await link.start();
    window = AppWindow(link, (id: clock, name: 'Clock'));
    surface = WindowSurface(AndroidWindowView(window: window));
    addTearDown(() {
      window.dispose();
      link.dispose();
    });
    await t.pumpWidget(
      DesktopApp(
        title: 'Test',
        localizationsDelegates: androidAppsL10nDelegates,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 150,
            child: WindowSurfaceScope(surface: surface, child: surface.content),
          ),
        ),
      ),
    );
    await t.pump();
    await window.resize(200, 150, 2);
    await t.pump();
    helper.take();
  }

  /// The action, the finger it is about and every finger, of each touch.
  List<Object> touches() {
    final seen = [
      for (final call in helper.calls)
        if (call.method == 'touch')
          [
            (call.arguments as Map)['action'],
            (call.arguments as Map)['index'],
            ...(call.arguments as Map)['pointers'] as Iterable<Object?>,
          ],
    ];
    helper.calls.clear();
    return seen;
  }

  testWidgets('touches reach the app in its own pixels', (t) async {
    await show(t);
    expect(find.byType(Texture), findsOneWidget);
    final first = await t.startGesture(const Offset(10, 20));
    await first.moveTo(const Offset(30, 40));
    final second = await t.startGesture(const Offset(50, 60), pointer: 9);
    await first.up();
    await second.up();
    expect(touches(), [
      [0, 0, 0, 20, 40],
      [2, 0, 0, 60, 80],
      [5, 1, 0, 60, 80, 1, 100, 120],
      [6, 0, 0, 60, 80, 1, 100, 120],
      [1, 0, 1, 100, 120],
    ]);
  });

  testWidgets('the wheel scrolls and the right button goes back', (t) async {
    await show(t);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await t.sendEventToBinding(mouse.hover(const Offset(10, 20)));
    await t.sendEventToBinding(mouse.scroll(const Offset(0, 50)));
    expect(helper.calls.single.arguments, {
      'display': 7,
      'x': 20.0,
      'y': 40.0,
      'across': 0.0,
      'up': -.5,
    });
    helper.take();
    await t.tapAt(
      const Offset(10, 20),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    expect(helper.take(), ['back']);
    // So does the one at its side. The other one there isn't a press.
    for (final side in [kBackMouseButton, kForwardMouseButton]) {
      await t.tapAt(
        const Offset(10, 20),
        buttons: side,
        kind: PointerDeviceKind.mouse,
      );
    }
    expect(helper.take(), ['back']);
  });

  testWidgets('keys reach the app', (t) async {
    await show(t);
    await t.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(
      [
        for (final call in helper.calls)
          ((call.arguments as Map)['logical'], (call.arguments as Map)['down']),
      ],
      [
        (LogicalKeyboardKey.keyA.keyId, true),
        (LogicalKeyboardKey.keyA.keyId, false),
      ],
    );
  });

  testWidgets('a text from the clipboard\'s history is pasted with Ctrl + V', (
    t,
  ) async {
    await show(t);
    Actions.invoke(
      FocusManager.instance.primaryFocus!.context!,
      const PasteTextIntent(SelectionChangedCause.keyboard),
    );
    await t.pump();
    final control = LogicalKeyboardKey.controlLeft.keyId;
    final v = LogicalKeyboardKey.keyV.keyId;
    expect(
      [
        for (final call in helper.calls)
          ((call.arguments as Map)['logical'], (call.arguments as Map)['down']),
      ],
      [(control, true), (v, true), (v, false), (control, false)],
    );
  });

  testWidgets('what has no place on a keyboard is typed as text', (t) async {
    await show(t);
    await simulateKeyDownEvent(
      LogicalKeyboardKey.keyA,
      physicalKey: PhysicalKeyboardKey.mediaPlayPause,
      character: 'Á',
    );
    await simulateKeyUpEvent(
      LogicalKeyboardKey.keyA,
      physicalKey: PhysicalKeyboardKey.mediaPlayPause,
    );
    expect((helper.calls.last.arguments as Map)['text'], 'Á');
    expect(helper.take(), ['type']);
  });

  testWidgets('Android hears once when the desktop goes to a monitor', (
    t,
  ) async {
    await show(t);
    link
      ..onMonitor = true
      ..onMonitor = true
      ..onMonitor = false;
    expect(
      [
        for (final call in helper.calls)
          (call.method, (call.arguments as Map)['on']),
      ],
      [('monitor', true), ('monitor', false)],
    );
  });

  testWidgets('a key still down is let go when the window closes', (t) async {
    await show(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    helper.take();
    await t.pumpWidget(const SizedBox());
    expect(helper.take(), ['key']);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  });

  testWidgets('Back leads the title bar, the phone\'s screen is in the menu', (
    t,
  ) async {
    await show(t);
    final [back, controls, toPhone] = surface.captionButtons.value;
    expect(back.placement, CaptionPlacement.leading);
    expect(back.label(), 'Back');
    back.onPressed();
    expect(helper.take(), ['back']);

    expect(controls.placement, CaptionPlacement.menu);
    expect(controls.label(), 'Game controls');
    expect(toPhone.placement, CaptionPlacement.menu);
    expect(toPhone.label(), 'Move to the phone\'s screen');
    var left = false;
    window.onLeft = () => left = true;
    toPhone.onPressed();
    expect(helper.take(), ['toPhone']);
    expect(left, isTrue);

    await t.pumpWidget(const SizedBox());
    await t.pump();
    expect(surface.captionButtons.value, isEmpty);
  });

  testWidgets('says when the app didn\'t open', (t) async {
    await show(t, opens: false);
    expect(find.text('Clock didn\'t open.'), findsOneWidget);
  });

  testWidgets('says when the helper ended', (t) async {
    await show(t);
    window.helperEnded();
    await t.pump();
    expect(find.byType(Texture), findsNothing);
    expect(
      find.textContaining('The helper for Android apps ended.'),
      findsOneWidget,
    );
  });
}
