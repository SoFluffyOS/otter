import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:fluffy_game_controls/fluffy_game_controls.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_android_apps/otter_android_apps.dart';

import 'fakes.dart';

void main() {
  late FakeHelper helper;
  late AndroidLink link;
  late AndroidApps apps;
  late MemoryGameLayoutStore layouts;
  late DesktopController controller;
  late DesktopPreferences prefs;

  /// How the app was opened.
  late Map<Object?, Object?> opened;

  /// A jump button 30 points from the corner, on Space.
  final jump = GameLayout(
    controls: [
      TapControl(
        const Spot(SpotSide.start, SpotSide.start, .2, .2),
        const GameKey(0x7002c, 'Space'),
      ),
    ],
  );

  /// The clock's window on a desktop, as a game with [layout].
  Future<WindowSurface> start(
    WidgetTester t, {
    GameLayout? layout,
    bool can = true,
  }) async {
    helper = FakeHelper()..canBeAlone = can;
    link = AndroidLink();
    layouts = MemoryGameLayoutStore();
    if (layout != null) {
      await layouts.write('com.example.clock', layout.encode());
    }
    apps = AndroidApps(link, layouts: layouts);
    controller = DesktopController(apps);
    prefs = DesktopPreferences();
    apps.attach(controller);
    await link.start();
    addTearDown(() {
      controller.dispose();
      prefs.dispose();
      apps.dispose();
      link.dispose();
    });
    final id = controller.open(const AppId('android:$clock'))!;
    await t.pumpWidget(
      DesktopApp(
        title: 'Test',
        localizationsDelegates: androidAppsL10nDelegates,
        home: FluffyDesktop(controller: controller, preferences: prefs),
      ),
    );
    await t.pumpAndSettle();
    opened =
        helper.calls.singleWhere((c) => c.method == 'open').arguments as Map;
    helper.take();
    return controller.getWindow(id)!.surface!;
  }

  /// Each touch: its action, the finger it is about, how many are down, and
  /// whether the app hears of a mouse.
  List<Object> touches() {
    final seen = [
      for (final call in helper.calls)
        if (call.method == 'touch')
          (
            (call.arguments as Map)['action'],
            (call.arguments as Map)['index'],
            ((call.arguments as Map)['pointers'] as List).length ~/ 3,
            (call.arguments as Map)['mouse'],
          ),
    ];
    helper.calls.clear();
    return seen;
  }

  CaptionButton? button(WindowSurface surface, CaptionPlacement placement) =>
      surface.captionButtons.value
          .where((b) => b.placement == placement && b.label().contains('game'))
          .firstOrNull;

  testWidgets('a key and a hand are two fingers of one touch', (t) async {
    await start(t, layout: jump);
    expect(find.text('Space'), findsOneWidget);
    await t.sendKeyDownEvent(LogicalKeyboardKey.space);
    final texture = t.getRect(find.byType(Texture));
    final place = (helper.calls.single.arguments as Map)['pointers'] as List;
    final ratio = t.view.devicePixelRatio;
    final reach = texture.size.shortestSide * .2 * ratio;
    expect(place, [0, closeTo(reach, .5), closeTo(reach, .5)]);
    touches();
    final mouse = await t.startGesture(
      texture.center,
      kind: PointerDeviceKind.mouse,
    );
    await t.sendKeyUpEvent(LogicalKeyboardKey.space);
    await mouse.up();
    // The mouse comes in as a finger: Android drops the others for a mouse.
    expect(touches(), [(5, 1, 2, false), (6, 0, 2, false), (1, 0, 1, false)]);
  });

  testWidgets('the title bar turns the controls off and on', (t) async {
    final surface = await start(t, layout: jump);
    final toggle = button(surface, CaptionPlacement.trailing)!;
    expect(toggle.selected, isTrue);
    toggle.onPressed();
    await t.pump();
    expect(button(surface, CaptionPlacement.trailing)!.selected, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    expect(helper.take(), ['key', 'key']);
  });

  testWidgets('an app without controls only has them in its menu, and they are '
      'kept for the next time', (t) async {
    final surface = await start(t);
    expect(button(surface, CaptionPlacement.trailing), isNull);
    surface.captionButtons.value
        .firstWhere((b) => b.label() == 'Game controls')
        .onPressed();
    await t.pumpAndSettle();
    await t.tap(find.text('Start with W A S D'));
    await t.pump();
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    final kept = GameLayout.decode((await layouts.read('com.example.clock'))!);
    expect(kept!.controls.single, isA<MoveControl>());
    expect(button(surface, CaptionPlacement.trailing), isNotNull);
    expect(touches(), isEmpty, reason: 'the game saw none of it');
  });

  testWidgets('a game without a control left forgets its file', (t) async {
    final surface = await start(t, layout: jump);
    surface.captionButtons.value
        .firstWhere((b) => b.label() == 'Game controls')
        .onPressed();
    await t.pumpAndSettle();
    await t.tap(find.text('Space'));
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.tap(find.text('Space'));
    await t.pump();
    await t.tap(
      find.byWidgetPredicate(
        (w) => w is DesktopIconButton && w.label == 'Remove this control',
      ),
    );
    await t.pump();
    await t.tap(find.text('Done'));
    await t.pump();
    expect(await layouts.read('com.example.clock'), isNull);
  });

  testWidgets('a key held in the app comes up when the editor opens', (
    t,
  ) async {
    final surface = await start(t, layout: jump);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyT);
    helper.take();
    surface.captionButtons.value
        .firstWhere((b) => b.label() == 'Game controls')
        .onPressed();
    await t.pump();
    final up = helper.calls.singleWhere((c) => c.method == 'key');
    expect((up.arguments as Map)['down'], isFalse);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyT);
    await t.pumpAndSettle();
  });

  testWidgets('a played key is no shortcut of the desktop', (t) async {
    const key = GameKey(0x7000e, 'K');
    await start(
      t,
      layout: GameLayout(
        controls: [jump.controls.single.withKey(KeySlot.press, key)],
      ),
    );
    expect(prefs.keymap.binding(DesktopCommand.close), 'ctrl+shift+k');
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pumpAndSettle();
    expect(controller.windows, hasLength(1));
    expect(helper.take(), containsAllInOrder(['touch', 'touch']));
  });

  testWidgets('Otter keeps the keyboard for an app with controls only', (
    t,
  ) async {
    Object? of(String method, String what) => [
      for (final call in helper.calls)
        if (call.method == method) (call.arguments as Map)[what],
    ].singleOrNull;

    final surface = await start(t);
    expect(opened['alone'], isFalse);
    void edit() => surface.captionButtons.value
        .firstWhere((b) => b.label() == 'Game controls')
        .onPressed();
    edit();
    await t.pumpAndSettle();
    await t.tap(find.text('Start with W A S D'));
    await t.pump();
    helper.take();
    await t.tap(find.text('Done'));
    await t.pump();
    expect(of('alone', 'on'), isTrue);

    // The next time, from the start.
    controller.close(controller.windows.single.id);
    await t.pumpAndSettle();
    helper.take();
    controller.open(const AppId('android:$clock'));
    await t.pumpAndSettle();
    expect(of('open', 'alone'), isTrue);
    expect(of('alone', 'on'), isNull);
  });

  testWidgets('an Android that gives the game every key offers no controls', (
    t,
  ) async {
    final surface = await start(t, can: false);
    expect([
      for (final b in surface.captionButtons.value) b.label(),
    ], isNot(contains('Game controls')));
  });

  testWidgets('a shooter takes the mouse, and gives it back when its window '
      'goes', (t) async {
    await start(
      t,
      layout: GameLayout(
        controls: [
          LookControl.usual(),
          TapControl(
            const Spot(SpotSide.start, SpotSide.start, .2, .2),
            GameKey.mouseLeft,
          ),
        ],
      ),
    );
    expect(apps.mouseHeld.value, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.backquote);
    await t.pump();
    expect(apps.mouseHeld.value, isTrue);
    touches();
    // Anywhere on the desktop, as the pointer stays where it was.
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 5));
    await mouse.moveBy(const Offset(20, 0));
    await mouse.down(const Offset(25, 5));
    expect(touches(), [(0, 0, 1, false), (2, 0, 1, false), (5, 1, 2, false)]);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(apps.mouseHeld.value, isFalse);
    expect(touches(), [(6, 0, 2, false), (1, 0, 1, false)]);
    await mouse.up();

    await t.sendKeyEvent(LogicalKeyboardKey.backquote);
    expect(apps.mouseHeld.value, isTrue);
    controller.close(controller.windows.single.id);
    await t.pumpAndSettle();
    expect(apps.mouseHeld.value, isFalse);
  });
}
