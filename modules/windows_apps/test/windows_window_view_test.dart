import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';
import 'package:otter_windows_apps/ui/windows_picture.dart';

import 'fakes.dart';

void main() {
  late FakeLink link;
  late WindowsWindow window;

  /// Gives the window's view [height] points.
  Future<void> layOut(WidgetTester t, double height) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              height: height,
              child: WindowsWindowView(window: window),
            ),
          ),
        ),
      ),
    );
  }

  /// Shows a window of 200 by 150 points, two pixels each.
  Future<void> show(WidgetTester t) async {
    link = FakeLink();
    window = WindowsWindow(
      5,
      program: r'C:\notepad.exe',
      title: 'Note',
      minimized: false,
      connect: () async => link,
      session: (_) {},
    )..resize(400, 300);
    addTearDown(window.markClosed);
    await t.pump();
    await layOut(t, 150);
    await t.pump();
    link.take();
  }

  testWidgets('a tiny program is enlarged, taps included', (t) async {
    await show(t);
    // Three times as large would be wider than its Otter window.
    link.say('b 1 200 100 300');
    expect(window.scale, 2);
    expect(window.fixedSize, (600, 200));
    expect(link.take(), ['v 5 200 200']);

    await t.tapAt(const Offset(60, 30), kind: PointerDeviceKind.mouse);
    expect(link.take(), containsAllInOrder(['m 60 30 1', 'm 60 30 0']));
    await t.tapAt(const Offset(80, 40));
    await t.pump(kDoubleTapTimeout);
    expect(link.take(), containsAllInOrder(['m 80 40 1', 'm 80 40 0']));

    // With more room it's as large as it's meant to be, and no larger.
    window.resize(900, 900);
    expect(window.scale, 3);
    expect(window.fixedSize, (600, 300));
    expect(link.take(), ['v 5 300 300']);

    // Others show as they are.
    link.say('b 1 200 100 100');
    expect(window.scale, 1);
    expect(link.take(), ['v 5 900 900']);
  });

  testWidgets('a game without a frame fills its Otter window', (t) async {
    await show(t);
    // 400 by 300 pixels for a game of 160 by 100, in the middle.
    link.say('b 0 160 100 100');
    expect(window.fixedSize, isNull, reason: 'any size will do');
    expect(window.scale, 2.5);
    expect(window.origin, const Offset(0, 25));
    expect(link.take(), ['v 5 200 200'], reason: 'as small as Windows allows');
    link.say('b 0 200 400 100');
    expect(window.scale, .75);
    expect(window.origin, const Offset(125, 0));
    expect(link.take(), ['v 5 200 400']);

    await t.tapAt(const Offset(100, 60), kind: PointerDeviceKind.mouse);
    expect(link.take(), contains('m 100 160 1'));
    await t.tapAt(const Offset(100, 60));
    expect(link.take(), contains('m 100 160 1'));

    // The game's own size stays when the Otter window's changes.
    window.resize(800, 800);
    expect(window.scale, 2);
    expect(link.take(), ['v 5 200 400']);
  });

  testWidgets('a dialog larger than the screen is shown smaller', (t) async {
    await show(t);
    link.say('b 1 500 300 100');
    expect(window.scale, .8);
    expect(window.fixedSize, (500, 240));
    expect(link.take(), ['v 5 500 375']);
    await t.tapAt(const Offset(180, 40), kind: PointerDeviceKind.mouse);
    expect(link.take(), contains('m 450 100 1'));

    // Not so small that nobody could read it.
    link.say('b 1 5000 300 100');
    expect(window.scale, .4);
  });

  testWidgets('a program that needs more room is shown smaller', (t) async {
    await show(t);
    // 400 by 300 pixels, for a program that takes no less than 500 by 200.
    link.say('b 2 0 0 100 500 200');
    expect(window.scale, .8);
    expect(window.fixedSize, isNull);
    expect(link.take(), ['v 5 500 375']);
    await t.tapAt(const Offset(180, 40), kind: PointerDeviceKind.mouse);
    expect(link.take(), contains('m 450 100 1'));

    // With enough room it shows as it is.
    window.resize(900, 900);
    expect(window.scale, 1);
    expect(link.take(), ['v 5 900 900']);
  });

  testWidgets('shows what comes through shared memory', (t) async {
    final folder = Directory.systemTemp.createTempSync('otter_windows');
    addTearDown(() => folder.deleteSync(recursive: true));
    await show(t);
    await t.runAsync(() async {
      // Two rows of two pixels, 12 bytes a row, after 4 other bytes. The
      // fourth byte of each pixel is anything.
      final bytes = [
        9, 9, 9, 9, //
        1, 2, 3, 0, 4, 5, 6, 7, 0, 0, 0, 0, //
        8, 9, 10, 0, 11, 12, 13, 0, 0, 0, 0, 0,
      ];
      link
        ..say('f 2 2 12 4', [memory(folder, bytes)])
        ..say('d 0 0 2 2');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    expect(window.picture!.pixels, [
      1, 2, 3, 0, 4, 5, 6, 7, //
      8, 9, 10, 0, 11, 12, 13, 0,
    ]);
    expect(link.take(), ['g'], reason: 'Windows may draw on');
    await t.pump();
    final painter = t
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(WindowsWindowView),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter;
    expect(painter, isNotNull);

    // A line can come in parts.
    link
      ..sayBytes('q 325'.codeUnits)
      ..sayBytes('13\ni 1 1'.codeUnits)
      ..sayBytes(' 1 9 0 0 2 2\n'.codeUnits);
    expect(window.pointer, 32513);
    expect(window.caret, const ui.Rect.fromLTWH(1, 1, 1, 9));
  });

  testWidgets('a tap clicks and a held finger right-clicks', (t) async {
    await show(t);
    await t.tapAt(const Offset(10, 20));
    expect(link.take(), [
      'm 20 40 0', // where the finger went down
      'm 20 40 0',
      'm 20 40 1',
      'm 20 40 0',
    ]);
    await t.pump(kDoubleTapTimeout);
    await t.longPressAt(const Offset(10, 20));
    expect(link.take().skip(1), ['m 20 40 0', 'm 20 40 2', 'm 20 40 0']);
  });

  testWidgets('a finger scrolls, or drags where Windows says so', (t) async {
    await show(t);
    var finger = await t.startGesture(const Offset(50, 100));
    link.say('g 1 100 200');
    await finger.moveBy(const Offset(0, -45));
    await finger.up();
    // Ten steps of a twelfth of a notch, toward the person.
    expect(link.take(), ['m 100 200 0', 'w -100']);

    finger = await t.startGesture(const Offset(50, 100));
    link.say('g 2 100 200');
    await finger.moveBy(const Offset(40, 0));
    await finger.up();
    expect(link.take(), [
      'm 100 200 0',
      'm 100 200 0',
      'm 100 200 1',
      'm 180 200 1',
      'm 180 200 0',
    ]);

    // Without an answer it scrolls after a moment.
    finger = await t.startGesture(const Offset(50, 60));
    await finger.moveBy(const Offset(45, 0));
    expect(link.take(), ['m 100 120 0']);
    await t.pump(const Duration(milliseconds: 200));
    expect(link.take(), ['h -100']);
    await finger.up();
  });

  testWidgets('a mouse points, presses and turns the wheel', (t) async {
    await show(t);
    final mouse = await t.createGesture(
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(5, 5));
    link.take();
    await mouse.moveTo(const Offset(6, 7));
    await mouse.down(const Offset(6, 7));
    await mouse.up();
    expect(link.take(), ['m 12 14 0', 'm 12 14 2', 'm 12 14 0']);
    await t.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(6, 7),
        scrollDelta: Offset(0, 300),
      ),
    );
    expect(link.take(), ['w -120'], reason: 'a notch at most');
  });

  testWidgets('the buttons at a mouse\'s side go to the program', (t) async {
    await show(t);
    for (final button in [kBackMouseButton, kForwardMouseButton]) {
      final mouse = await t.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: button,
      );
      await mouse.addPointer(location: const Offset(6, 7));
      link.take();
      await mouse.down(const Offset(6, 7));
      await mouse.up();
      expect(link.take(), ['m 12 14 $button', 'm 12 14 0']);
      await mouse.removePointer();
    }
  });

  testWidgets('keys go as Windows\' codes', (t) async {
    await show(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyA, character: 'a');
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    expect(link.take(), ['k 65 1 97', 'k 65 0']);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    expect(link.take(), ['k 17 1', 'k 83 1', 'k 83 0']);

    // A window that loses the keyboard holds no key down.
    FocusManager.instance.primaryFocus!.unfocus();
    await t.pump();
    expect(link.take(), ['k 17 0']);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  });

  testWidgets('Ctrl+V brings the device\'s clipboard first', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': 'a\nb'} : null,
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await show(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyV);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pump();
    final lines = link.take();
    final paste = lines.indexOf('k 86 1');
    expect(lines.indexOf(r'p a\nb'), inInclusiveRange(0, paste));
    expect(lines.where((l) => l.startsWith('k 86')), ['k 86 1', 'k 86 0']);
    expect(lines.last, 'k 17 0');

    // From the history of what was copied.
    Actions.invoke(
      FocusManager.instance.primaryFocus!.context!,
      const PasteTextIntent(SelectionChangedCause.keyboard),
    );
    await t.pump();
    expect(
      link.take(),
      containsAllInOrder([r'p a\nb', 'k 17 1', 'k 86 1', 'k 86 0', 'k 17 0']),
    );
  });

  testWidgets('the on-screen keyboard types where text goes', (t) async {
    await show(t);
    await t.tapAt(const Offset(10, 20));
    await t.pump();
    expect(t.testTextInput.isVisible, isFalse, reason: 'no text there');
    link.say('i 20 40 1 16 0 0 400 300');
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);
    link.take();

    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'helo',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    await t.pump();
    expect(link.take(), ['t helo']);
    // The keyboard corrects the word.
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hello\n',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    await t.pump();
    expect(link.take(), [
      'k 8 1', 'k 8 0', //
      't lo',
      'k 13 1', 'k 13 0',
    ]);

    // Text goes nowhere for longer than a caret takes to move.
    link.say('i 0 0 0 0 0 0 0 0');
    await t.pump(const Duration(milliseconds: 100));
    expect(t.testTextInput.isVisible, isTrue);
    await t.pump(const Duration(milliseconds: 300));
    expect(t.testTextInput.isVisible, isFalse);
  });

  testWidgets('a long text starts over once typing pauses, and loses no '
      'letter', (t) async {
    await show(t);
    link.say('i 20 40 1 16 0 0 400 300');
    await t.tapAt(const Offset(10, 20));
    await t.pump();
    link.take();
    Future<List<String>> type(String text) async {
      t.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      );
      await t.pump();
      return link.take();
    }

    final long = 'abcdefg ' * 9;
    expect(await type(long), ['t $long']);
    expect(await type('${long}x'), ['t x']);
    expect(t.testTextInput.editingState?['text'], isEmpty, reason: 'at first');
    t.testTextInput.log.clear();
    await t.pump(const Duration(milliseconds: 300));
    expect(t.testTextInput.log, isEmpty, reason: 'more may come');
    await t.pump(const Duration(milliseconds: 100));
    expect(t.testTextInput.editingState?['text'], isEmpty);
    expect(t.testTextInput.log, hasLength(1));

    // Typed before the keyboard heard, and after.
    expect(await type('${long}xy'), ['t y']);
    expect(await type('${long}xyz'), ['t z']);
    expect(await type('a'), ['t a']);
    expect(await type('ab'), ['t b']);

    // A key that isn't in the text ends the keyboard's word.
    for (final press in [
      () => t.testTextInput.receiveAction(TextInputAction.newline),
      () => t.sendKeyEvent(LogicalKeyboardKey.tab),
    ]) {
      await press();
      expect(t.testTextInput.editingState?['text'], isEmpty);
      link.take();
      expect(await type('c'), ['t c']);
      t.testTextInput.log.clear();
    }
    await t.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    expect(t.testTextInput.log, isEmpty);
  });

  testWidgets('the text cursor shows above the on-screen keyboard', (t) async {
    await show(t);
    link.say('i 20 220 1 16 0 0 400 300');
    double top() => t.getTopLeft(find.byType(WindowsPictureView)).dy;
    expect(top(), 0);

    // The keyboard takes 70 of the 150 points, and the program keeps all.
    t.view.viewInsets = const FakeViewPadding(bottom: 70);
    addTearDown(t.view.reset);
    await layOut(t, 80);
    expect(t.getSize(find.byType(WindowsPictureView)).height, 150);
    expect(top(), 80 - (118 + 24));
    // A tap is where the picture is now.
    await t.tapAt(const Offset(50, 10), kind: PointerDeviceKind.mouse);
    expect(link.take(), contains('m 100 144 1'));

    // Text near the top needs no room, and at the bottom there is no more.
    link.say('i 20 10 1 16 0 0 400 300');
    await t.pump();
    expect(top(), 0);
    link.say('i 20 290 1 10 0 0 400 300');
    await t.pump();
    expect(top(), 80 - 150);

    t.view.viewInsets = FakeViewPadding.zero;
    await layOut(t, 150);
    expect(top(), 0);
  });

  testWidgets('a game that holds the mouse hears how far it went', (t) async {
    await show(t);
    window.active = true;
    link
      ..say('m 1')
      ..take();
    expect(window.holdsMouse, isTrue);
    // Two pixels to the point. Halves aren't lost.
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(50, 50));
    link.take();
    await mouse.moveBy(const Offset(3, -2));
    expect(link.take(), ['m 106 96 0 6 -4']);
    await mouse.moveBy(const Offset(.25, 0));
    await mouse.moveBy(const Offset(.25, 0));
    expect(link.take().last, endsWith(' 1 0'));
    await mouse.down(const Offset(53.5, 48));
    expect(link.take().last, 'm 107 96 1 0 0');
    await mouse.up();
    await mouse.removePointer();
    link.take();

    // A finger turns the view, and a tap shoots.
    final finger = await t.startGesture(const Offset(100, 50));
    await finger.moveBy(const Offset(40, 0));
    expect(link.take(), ['m 280 100 0 80 0']);
    await finger.up();
    expect(link.take(), isEmpty);
    await t.tapAt(const Offset(100, 50));
    expect(link.take(), [
      'm 200 100 0 0 0', //
      'm 200 100 1 0 0',
      'm 200 100 0 0 0',
    ]);

    link.say('m 0');
    expect(window.holdsMouse, isFalse);
    window.point(1, 2, 0);
    expect(link.take(), ['m 1 2 0']);
  });
}
