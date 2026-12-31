import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_display/testing.dart';
import 'package:otter_monitor/otter_monitor.dart';

void main() {
  group('on the phone', () {
    late FakeDisplayService displays;
    late MonitorViewModel monitor;
    late MemoryMonitorPreferences preferences;

    setUp(() {
      displays = FakeDisplayService();
      preferences = MemoryMonitorPreferences();
      monitor = MonitorViewModel(displays, preferences);
    });
    tearDown(() => monitor.dispose());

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

    testWidgets('a monitor opens Otter and the phone becomes its touchpad', (
      t,
    ) async {
      await mount(t);
      expect(find.text('Otter is on HDMI screen'), findsNothing);
      displays.attach(FakeDisplayService.monitor());
      await t.pump();
      expect(await displays.openDisplay(), 2);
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

    testWidgets('the phone can go back to its desktop and return', (t) async {
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      await t.tap(find.bySemanticsLabel('Use the phone'));
      await t.pump();
      expect(displays.screenOn, isFalse);
      expect(find.text('Touchpad'), findsOneWidget);
      await t.tap(find.text('Touchpad'));
      await t.pump();
      expect(find.text('Otter is on HDMI screen'), findsOneWidget);
    });

    testWidgets('closed stays closed until the monitor is plugged in again', (
      t,
    ) async {
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      await t.tap(find.bySemanticsLabel('Stop showing on HDMI screen'));
      await t.pump();
      expect(await displays.openDisplay(), isNull);
      expect(find.text('Open there'), findsOneWidget);
      await monitor.resumed();
      expect(await displays.openDisplay(), isNull);

      displays.remove(2);
      displays.attach(FakeDisplayService.monitor());
      await t.pump();
      expect(await displays.openDisplay(), 2);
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
      expect(
        find.text('Its windows come back when you plug it in again.'),
        findsOneWidget,
      );
      await t.tap(find.text('OK'));
      await t.pump();
      expect(find.text("HDMI screen isn't connected anymore"), findsNothing);
    });

    testWidgets('closing by hand is no unplugging', (t) async {
      displays.attach(FakeDisplayService.monitor());
      await mount(t);
      await monitor.close();
      await t.pump();
      expect(monitor.problem, isNull);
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

    testWidgets('the phone\'s keyboard may put letters together, as Telex '
        'does, and learns nothing', (t) async {
      await mount(t);
      displays.attach(FakeDisplayService.monitor());
      await t.pump();
      await displays.openDisplay();
      await t.pump();
      final field = t.widget<EditableText>(find.byType(EditableText));
      expect(field.enableSuggestions, isTrue);
      expect(field.autocorrect, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
    });

    test('settings are kept', () async {
      await monitor.start();
      await monitor.updateSettings(const MonitorSettings(speed: 2));
      expect(MonitorSettings.decode(preferences.snapshot).speed, 2);
    });
  });

  group('on the monitor', () {
    testWidgets('the phone clicks, types and runs commands', (t) async {
      t.view.physicalSize = const Size(800, 600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final phone = FakeDisplayService();
      final screen = FakeDisplayService(engine: EngineRole.monitor);
      FakeDisplayService.link(phone, screen);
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
    });
  });
}
