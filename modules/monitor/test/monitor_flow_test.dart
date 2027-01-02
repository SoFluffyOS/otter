import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_display/testing.dart';
import 'package:otter_monitor/otter_monitor.dart';

void main() {
  late FakeDisplayService displays;
  late MonitorViewModel monitor;
  late MemoryMonitorPreferences preferences;

  Future<void> mount(WidgetTester t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await monitor.start();
    await t.pumpWidget(
      DesktopApp(
        localizationsDelegates: monitorL10nDelegates,
        home: ListenableBuilder(
          listenable: monitor,
          builder: (context, _) => monitor.touchpad
              ? TouchpadPage(monitor: monitor)
              : Align(
                  alignment: Alignment.topCenter,
                  child: MonitorBanner(monitor: monitor),
                ),
        ),
      ),
    );
    await t.pump();
  }

  group('the desktop', () {
    setUp(() {
      displays = FakeDisplayService();
      preferences = MemoryMonitorPreferences();
      monitor = MonitorViewModel(displays, preferences);
    });
    tearDown(() => monitor.dispose());

    testWidgets('goes to a monitor as one is plugged in', (t) async {
      await mount(t);
      expect(monitor.onMonitor, isFalse);
      displays.attach(FakeDisplayService.monitor());
      await t.pump();
      expect(await displays.openDisplay(), 2);
      expect(monitor.onMonitor, isTrue);
      expect(monitor.touchpad, isFalse, reason: 'another engine shows it');
      expect(displays.screenOn, isFalse);
    });

    testWidgets('comes back when the touchpad asks, and stays until the '
        'monitor is plugged in again', (t) async {
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      expect(monitor.onMonitor, isTrue);
      displays.deliver(const ReturnRequested().encode());
      await t.pump();
      expect(await displays.openDisplay(), isNull);
      expect(monitor.onMonitor, isFalse);
      expect(monitor.problem, isNull, reason: 'closing is no unplugging');
      expect(find.text('Open there'), findsOneWidget);
      await monitor.resumed();
      expect(await displays.openDisplay(), isNull);

      displays.remove(2);
      displays.attach(FakeDisplayService.monitor());
      await t.pump();
      expect(await displays.openDisplay(), 2);
    });

    testWidgets('closed on the monitor itself, it does not open there again '
        'by itself', (t) async {
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      await displays.close();
      await monitor.resumed();
      await t.pump();
      expect(await displays.openDisplay(), isNull);
      expect(find.text('Open there'), findsOneWidget);
    });

    testWidgets('without automatic opening, Otter offers the monitor', (
      t,
    ) async {
      preferences.snapshot = const MonitorSettings(autoOpen: false).encode();
      displays.attach(FakeDisplayService.monitor(name: 'Studio Display'));
      await mount(t);
      expect(find.text('Studio Display is attached'), findsOneWidget);
      await t.tap(find.text('Open there'));
      await t.pump();
      expect(await displays.openDisplay(), 2);
    });

    testWidgets('says when the phone does not allow the monitor', (t) async {
      displays.refuse = OpenOutcome.notAllowed;
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      expect(
        find.text("This phone doesn't let Otter show on the monitor"),
        findsOneWidget,
      );
      await t.tap(find.text('OK'));
      await t.pump();
      expect(monitor.problem, isNull);
    });

    testWidgets('an unplugged monitor gives the phone back', (t) async {
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      displays.remove(2);
      await t.pump();
      expect(monitor.showing, isFalse);
      expect(find.text('Otter is on HDMI screen'), findsNothing);
      expect(displays.screenOn, isFalse);
      expect(find.text("HDMI screen isn't connected anymore"), findsOneWidget);
      expect(find.text('Its windows are on this phone now.'), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pump();
      expect(find.text("HDMI screen isn't connected anymore"), findsNothing);
    });

    testWidgets('says once why a mirroring monitor stays a mirror', (t) async {
      displays.attach(FakeDisplayService.monitor(canOpen: false));
      await mount(t);
      expect(find.text('HDMI screen mirrors this phone'), findsOneWidget);
      expect(await displays.openDisplay(), isNull);
      await t.tap(find.text('OK'));
      await t.pump();
      expect(find.text('HDMI screen mirrors this phone'), findsNothing);
      await monitor.resumed();
      await t.pump();
      expect(find.text('HDMI screen mirrors this phone'), findsNothing);
    });

    test('settings are kept', () async {
      await monitor.start();
      await monitor.updateSettings(const MonitorSettings(speed: 2));
      expect(MonitorSettings.decode(preferences.snapshot).speed, 2);
    });
  });

  group('the touchpad', () {
    setUp(() {
      displays = FakeDisplayService(
        engine: EngineRole.touchpad,
        monitors: [FakeDisplayService.monitor()],
        openOn: 2,
      );
      preferences = MemoryMonitorPreferences();
      monitor = MonitorViewModel(displays, preferences);
    });
    tearDown(() => monitor.dispose());

    testWidgets('the phone is the touchpad of the monitor', (t) async {
      await mount(t);
      expect(
        MonitorMessage.decode(displays.sent.single),
        isA<StateRequested>(),
        reason: 'the desktop told its state before this engine ran',
      );
      expect(find.text('Otter is on HDMI screen'), findsOneWidget);
      expect(displays.screenOn, isTrue, reason: 'the touchpad stays lit');

      final pad = find.bySemanticsLabel('Touchpad for HDMI screen');
      final gesture = await t.startGesture(t.getCenter(pad));
      await gesture.moveBy(const Offset(30, 0));
      await t.pump(const Duration(milliseconds: 20));
      await gesture.up();
      await t.pump(const Duration(milliseconds: 20));
      final moves = displays.sent
          .map(MonitorMessage.decode)
          .whereType<PointerMoved>();
      expect(moves.fold(0.0, (x, m) => x + m.dx), greaterThanOrEqualTo(30));

      await t.tap(find.bySemanticsLabel('Search apps'));
      await t.pump(const Duration(milliseconds: 20));
      expect(
        MonitorMessage.decode(displays.sent.last)?.toJson(),
        const CommandRequested('launcher').toJson(),
      );
    });

    testWidgets('the phone goes dark after a while without a touch, and is '
        'a touchpad still', (t) async {
      await mount(t);
      double black() => t
          .widget<AnimatedOpacity>(
            find.byWidgetPredicate(
              (w) =>
                  w is AnimatedOpacity &&
                  w.child is ColoredBox &&
                  (w.child! as ColoredBox).color == const Color(0xff000000),
            ),
          )
          .opacity;
      Iterable<T> told<T>() =>
          displays.sent.map(MonitorMessage.decode).whereType<T>();
      const minute = Duration(seconds: 61);
      final search = t.getCenter(find.bySemanticsLabel('Search apps'));

      await t.pump(const Duration(seconds: 50));
      await t.tapAt(const Offset(200, 20));
      await t.pump(const Duration(seconds: 50));
      expect(black(), 0, reason: 'a touch starts the wait anew');
      await t.pump(minute);
      expect(black(), 1);
      expect(displays.screenDim, isTrue);
      expect(displays.screenOn, isTrue);

      // A button nobody can see isn't pressed.
      displays.sent.clear();
      await t.tapAt(search);
      await t.pump(const Duration(milliseconds: 600));
      expect(displays.sent, isEmpty);
      expect(black(), 0);
      expect(displays.screenDim, isFalse);
      await t.tapAt(search);
      await t.pump(const Duration(milliseconds: 20));
      expect(told<CommandRequested>(), hasLength(1));

      // Sliding works from anywhere, and lights it up.
      await t.pump(minute);
      expect(black(), 1);
      final finger = await t.startGesture(search);
      await finger.moveBy(const Offset(-30, 0));
      await t.pump(const Duration(milliseconds: 200));
      await finger.moveBy(const Offset(-30, 0));
      await t.pump(const Duration(milliseconds: 20));
      expect(
        told<PointerMoved>().fold(0.0, (x, m) => x + m.dx),
        lessThanOrEqualTo(-60),
        reason: 'the touch goes on after the light is back',
      );
      await t.pump(minute);
      expect(black(), 0, reason: 'a finger is still there');
      await finger.up();

      // The phone's keyboard has to be seen.
      await t.tap(find.bySemanticsLabel('Keyboard'));
      await t.pump(minute);
      await t.pump(minute);
      expect(black(), 0);
      await t.tap(find.bySemanticsLabel('Keyboard'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(minute);
      expect(black(), 1);

      // The monitor taking the focus doesn't light it, coming back does.
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(displays.screenDim, isTrue);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(displays.screenDim, isFalse);
      await t.pump(minute);
      expect(displays.screenDim, isTrue);

      await monitor.updateSettings(const MonitorSettings(darken: false));
      await t.pump();
      expect(displays.screenDim, isFalse);
      await t.pump(minute);
      expect(black(), 0);
    });

    testWidgets('the phone can go back to its desktop and return', (t) async {
      await mount(t);
      await t.tap(find.bySemanticsLabel('Use the phone'));
      await t.pump();
      expect(displays.screenOn, isFalse);
      expect(find.text('Touchpad'), findsOneWidget);
      await t.tap(find.text('Touchpad'));
      await t.pump();
      expect(find.text('Otter is on HDMI screen'), findsOneWidget);
    });

    testWidgets('it stays the touchpad until its engine ends, whatever the '
        'monitors do', (t) async {
      await mount(t);
      displays.attach(FakeDisplayService.monitor(id: 3));
      displays.forget(2);
      await t.pump();
      expect(monitor.touchpad, isTrue);
      expect(monitor.problem, isNull);
    });

    testWidgets('its button asks the desktop to come back', (t) async {
      await mount(t);
      await t.tap(find.bySemanticsLabel('Stop showing on HDMI screen'));
      await t.pump();
      expect(MonitorMessage.decode(displays.sent.last), isA<ReturnRequested>());
      expect(
        await displays.openDisplay(),
        2,
        reason: 'the desktop does it, and remembers',
      );
      expect(monitor.touchpad, isTrue, reason: 'until its engine ends');
    });

    testWidgets('its keyboard button follows the phone\'s keyboard, and asks '
        'again when that didn\'t come', (t) async {
      await mount(t);
      final field = t.widget<EditableText>(find.byType(EditableText));
      int asked() =>
          t.testTextInput.log.where((c) => c.method == 'TextInput.show').length;
      void keyboard({required bool up}) =>
          t.view.viewInsets = FakeViewPadding(bottom: up ? 300 : 0);
      const patience = Duration(milliseconds: 500);

      await t.tap(find.bySemanticsLabel('Keyboard'));
      await t.pump();
      expect(field.focusNode.hasFocus, isTrue);
      final first = asked();
      await t.pump(patience);
      expect(asked(), first + 1, reason: 'Android missed the first');
      keyboard(up: true);
      await t.pump();
      expect(find.bySemanticsLabel('Hide keyboard'), findsOneWidget);

      // Put away with Back, one press brings it back.
      keyboard(up: false);
      await t.pump();
      await t.tap(find.bySemanticsLabel('Keyboard'));
      expect(asked(), first + 2);
      keyboard(up: true);
      await t.pump(patience);
      expect(field.focusNode.hasFocus, isTrue);
      await t.tap(find.bySemanticsLabel('Hide keyboard'));
      await t.pump();
      expect(field.focusNode.hasFocus, isFalse);

      // With one plugged in, none shows, and the button still turns it off.
      keyboard(up: false);
      await t.pump();
      await t.tap(find.bySemanticsLabel('Keyboard'));
      await t.pump(patience);
      expect(field.focusNode.hasFocus, isTrue);
      await t.tap(find.bySemanticsLabel('Keyboard'));
      await t.pump(patience);
      expect(field.focusNode.hasFocus, isFalse);
    });

    testWidgets('a keyboard plugged into the phone types on the monitor', (
      t,
    ) async {
      await mount(t);
      List<String> told() {
        final keys = displays.sent
            .map(MonitorMessage.decode)
            .whereType<KeyChanged>()
            .map((k) => '${k.phase.name} ${k.character ?? k.key}')
            .toList();
        displays.sent.clear();
        return keys;
      }

      final control = LogicalKeyboardKey.controlLeft.keyId;
      displays.sent.clear();
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      expect(told(), ['down a', 'up ${LogicalKeyboardKey.keyA.keyId}']);
      await t.sendKeyEvent(LogicalKeyboardKey.audioVolumeUp);
      expect(told(), isEmpty, reason: 'the volume is the phone\'s');

      // With the keyboard button on, an input method may put letters
      // together, and shortcuts still go.
      await t.tap(find.bySemanticsLabel('Keyboard'));
      await t.pump(const Duration(milliseconds: 500));
      displays.sent.clear();
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      expect(told(), isEmpty);
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyDownEvent(LogicalKeyboardKey.keyL);
      expect(told(), hasLength(2));

      // Android gives the keys to another screen: their releases too.
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(told(), ['up $control', 'up ${LogicalKeyboardKey.keyL.keyId}']);
      await t.sendKeyUpEvent(LogicalKeyboardKey.keyL);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(told(), isEmpty);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('the phone\'s keyboard may put letters together, as Telex '
        'does, and learns nothing', (t) async {
      await mount(t);
      final field = t.widget<EditableText>(find.byType(EditableText));
      expect(field.enableSuggestions, isTrue);
      expect(field.autocorrect, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
    });
  });

  group('on the monitor', () {
    testWidgets('the phone clicks, types and runs commands', (t) async {
      t.view.physicalSize = const Size(800, 600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final phone = FakeDisplayService(engine: EngineRole.touchpad);
      final screen = FakeDisplayService();
      FakeDisplayService.link(screen, phone);
      final commands = <String>[];
      final text = TextEditingController();
      addTearDown(text.dispose);
      var pressed = 0;
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: monitorL10nDelegates,
          home: MonitorFrame(
            link: MonitorLink(screen),
            onCommand: commands.add,
            child: Column(
              children: [
                SizedBox(
                  width: 200,
                  height: 100,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => pressed++,
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: EditableText(
                    controller: text,
                    focusNode: FocusNode(),
                    style: const TextStyle(fontSize: 14),
                    cursorColor: const Color(0xff000000),
                    backgroundCursorColor: const Color(0xff888888),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pump();
      final told = screen.sent
          .map(MonitorMessage.decode)
          .whereType<MonitorState>();
      expect(told.single.width, 800);

      // The pointer starts in the middle of the monitor.
      final link = MonitorLink(phone);
      link.send(const PointerMoved(0, -250));
      link.flush();
      link.send(const ButtonClicked(PointerButton.primary));
      await t.pump(kDoubleTapTimeout);
      expect(pressed, 1);

      await t.tap(find.byType(EditableText));
      await t.pump();
      expect(
        screen.sent
            .map(MonitorMessage.decode)
            .whereType<MonitorState>()
            .last
            .typing,
        isTrue,
      );
      link.send(const TextTyped(deleted: 0, inserted: 'Hi'));
      await t.pump();
      expect(text.text, 'Hi');

      link.send(const CommandRequested('launcher'));
      expect(commands, ['launcher']);

      // A touchpad that starts later hears it all again.
      screen.sent.clear();
      link.send(const StateRequested());
      final again = MonitorMessage.decode(screen.sent.single);
      expect(again, isA<MonitorState>());
      expect((again! as MonitorState).typing, isTrue);
    });

    testWidgets('a swipe on the phone turns the view in a game further than '
        'it moves the pointer', (t) async {
      final phone = FakeDisplayService(engine: EngineRole.touchpad);
      final screen = FakeDisplayService();
      FakeDisplayService.link(screen, phone);
      final held = ValueNotifier(false);
      addTearDown(held.dispose);
      final events = <PointerEvent>[];
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: monitorL10nDelegates,
          home: MonitorFrame(
            link: MonitorLink(screen),
            mouseHeld: held,
            pointer: RemotePointer(dispatch: events.add),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await t.pump();
      final link = MonitorLink(phone);
      void swipe() => link
        ..send(const PointerMoved(20, -10))
        ..flush();

      swipe();
      expect(events.last.delta, const Offset(20, -10));
      final at = events.last.position;
      held.value = true;
      swipe();
      expect(events.last.delta, const Offset(60, -30));
      expect(events.last.position, at);
    });
  });
}
