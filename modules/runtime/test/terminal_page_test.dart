import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/ui/terminal_keys.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';
import 'package:xterm2/xterm.dart';

import 'fake_runtime.dart';

void main() {
  Future<TerminalViewModel> mount(
    WidgetTester t,
    LinuxRuntime runtime, {
    bool touch = false,
    ValueNotifier<String>? title,
  }) async {
    final model = TerminalViewModel(runtime);
    addTearDown(model.dispose);
    await t.pumpWidget(
      DesktopApp(
        localizationsDelegates: runtimeL10nDelegates,
        home: FluffyDensityScope(
          density: touch ? FluffyDensity.compactTouch : FluffyDensity.pointer,
          child: TerminalPage(model: model, title: title),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    return model;
  }

  testWidgets('opens a shell that fits the window and takes typing', (t) async {
    final runtime = FakeRuntime();
    final title = ValueNotifier('');
    addTearDown(title.dispose);
    final model = await mount(t, runtime, title: title);
    expect(model.status, TerminalStatus.running);
    final size = runtime.session.size;
    expect(size.columns, greaterThan(40));
    expect(size, (
      columns: model.terminal.viewWidth,
      rows: model.terminal.viewHeight,
    ));
    // It has the keyboard without a click.
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(runtime.session.takeTyped(), '\r\x1b[A\t');
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyC);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(runtime.session.takeTyped(), '\x03');
    // The window's title follows the shell.
    runtime.session.print('\x1b]7;file:///srv/notes\x1b\\');
    await t.pump();
    await t.pump();
    expect(title.value, 'notes');
    // A mouse comes with a keyboard: no row of keys.
    expect(find.byType(TerminalKeys), findsNothing);
  });

  testWidgets('touch gets a row of keys a finger can hit', (t) async {
    final runtime = FakeRuntime();
    final model = await mount(t, runtime, touch: true);
    expect(t.getSize(find.byType(TerminalKeys)).height, TerminalKeys.height);
    for (final name in ['Esc', 'Tab', 'Ctrl', 'Up arrow', 'Paste']) {
      final size = t.getSize(find.bySemanticsLabel(name).first);
      expect(size.shortestSide, greaterThanOrEqualTo(40), reason: name);
    }
    await t.tap(find.bySemanticsLabel('Up arrow'));
    await t.tap(find.bySemanticsLabel('Tab'));
    expect(runtime.session.takeTyped(), '\x1b[A\t');
    // Holding Ctrl moves nothing.
    final before = t.getRect(find.bySemanticsLabel('Up arrow'));
    await t.tap(find.bySemanticsLabel('Ctrl'));
    await t.pump();
    expect(model.controlHeld, isTrue);
    expect(t.getRect(find.bySemanticsLabel('Up arrow')), before);
    model.terminal.textInput('d');
    expect(runtime.session.takeTyped(), '\x04');
    await t.pumpAndSettle();
  });

  testWidgets('a large screen gets them while its keyboard is open', (t) async {
    await mount(t, FakeRuntime());
    expect(find.byType(TerminalKeys), findsNothing);
    t.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(t.view.reset);
    await t.pump();
    expect(find.byType(TerminalKeys), findsOneWidget);
    t.view.resetViewInsets();
    await t.pump();
    expect(find.byType(TerminalKeys), findsNothing);
  });

  testWidgets('a switch lets the keyboard type whole words', (t) async {
    final runtime = FakeRuntime();
    final model = await mount(t, runtime, touch: true);
    bool suggests() =>
        t.testTextInput.setClientArgs!['enableSuggestions']! as bool;
    expect(suggests(), isFalse, reason: 'off until asked for');

    await t.tap(find.bySemanticsLabel('Type whole words'));
    await t.pump();
    expect(model.wholeWords, isTrue);
    expect(suggests(), isTrue);
    expect(
      t.testTextInput.setClientArgs!['enableIMEPersonalizedLearning'],
      isFalse,
      reason: 'a password may be typed here',
    );

    Future<void> compose(String word) async {
      const start = '  ';
      t.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '$start$word',
          selection: TextSelection.collapsed(
            offset: start.length + word.length,
          ),
          composing: TextRange(
            start: start.length,
            end: start.length + word.length,
          ),
        ),
      );
      await t.pump();
    }

    // The word goes before the key.
    await compose('chú');
    expect(runtime.session.takeTyped(), isEmpty);
    await t.tap(find.bySemanticsLabel('Tab'));
    expect(runtime.session.takeTyped(), 'chú\t');

    // Ctrl takes the next letter by itself, and then words go on.
    await compose('ca');
    await t.tap(find.bySemanticsLabel('Ctrl'));
    await t.pump();
    expect(runtime.session.takeTyped(), 'ca');
    expect(suggests(), isFalse);
    model.terminal.textInput('c');
    await t.pump();
    expect(runtime.session.takeTyped(), '\x03');
    expect(suggests(), isTrue);
    await t.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the row of keys fits a narrow window', (t) async {
    t.view.physicalSize = const Size(260, 400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await mount(t, FakeRuntime(), touch: true);
    expect(t.takeException(), isNull);
    // The clipboard's key stays in view at the end.
    expect(t.getRect(find.bySemanticsLabel('Paste')).right, lessThan(260));
  });

  testWidgets('every key is in view at a phone\'s width', (t) async {
    // A 360 pt phone, less the desktop's and the window's edges.
    t.view.physicalSize = const Size(328, 500);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await mount(t, FakeRuntime(), touch: true);
    final right = t.getRect(find.bySemanticsLabel('Right arrow'));
    final paste = t.getRect(find.bySemanticsLabel('Paste'));
    expect(right.right, lessThanOrEqualTo(paste.left));
    expect(paste.right, lessThanOrEqualTo(328));
  });

  testWidgets('one key copies a selection, and pastes without one', (t) async {
    String? clipboard = 'echo hi';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') return {'text': clipboard};
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    final runtime = FakeRuntime();
    await mount(t, runtime, touch: true);
    await t.tap(find.bySemanticsLabel('Paste'));
    await t.pumpAndSettle();
    expect(runtime.session.takeTyped(), contains('echo hi'));
    runtime.session.print('otter');
    await t.pump();
    await t.pump();
    final view = t.widget<TerminalView>(find.byType(TerminalView));
    final buffer = view.terminal.buffer;
    view.controller!.setSelection(
      buffer.createAnchor(0, 0),
      buffer.createAnchor(5, 0),
    );
    await t.pump();
    // Twice in a row still never pastes.
    await t.tap(find.bySemanticsLabel('Copy'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Copy'));
    await t.pumpAndSettle();
    expect(clipboard, 'otter');
    expect(runtime.session.takeTyped(), isEmpty);
  });

  testWidgets('copies the selection and pastes', (t) async {
    String? clipboard = 'echo hi';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') return {'text': clipboard};
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    final runtime = FakeRuntime();
    await mount(t, runtime);
    runtime.session.print('otter');
    await t.pump();
    await t.pump();

    Future<void> pick(String entry) async {
      await t.tapAt(
        t.getCenter(find.byType(TerminalView)),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await t.pumpAndSettle();
      await t.tap(find.text(entry));
      await t.pumpAndSettle();
    }

    await pick('Paste');
    expect(runtime.session.takeTyped(), contains('echo hi'));
    await pick('Select all');
    await pick('Copy');
    expect(clipboard?.trim(), 'otter');
  });

  testWidgets('says the shell ended and starts another', (t) async {
    final runtime = FakeRuntime();
    final model = await mount(t, runtime, touch: true);
    runtime.session.end(2);
    await t.pumpAndSettle();
    expect(find.text('The shell ended with code 2.'), findsOneWidget);
    expect(find.byType(TerminalKeys), findsNothing);
    await t.tap(find.text('Start again'));
    await t.pump();
    await t.pump();
    expect(runtime.sessions, hasLength(2));
    expect(model.status, TerminalStatus.running);
    expect(find.text('Start again'), findsNothing);
    await t.pumpAndSettle();
  });

  testWidgets('says why the shell couldn\'t start', (t) async {
    await mount(t, FakeRuntime(failure: 'permission denied'));
    expect(
      find.text('The shell couldn\'t start: permission denied'),
      findsOneWidget,
    );
    expect(find.text('Start again'), findsOneWidget);
  });

  testWidgets('a browser explains why there is no terminal', (t) async {
    await mount(t, const UnavailableRuntime());
    expect(
      find.textContaining('A browser can\'t run commands'),
      findsOneWidget,
    );
    expect(find.byType(TerminalView), findsNothing);
  });

  group('files from Files', () {
    /// Drags [paths] from beside the Terminal onto it; not yet let go.
    Future<TestGesture> drag(
      WidgetTester t,
      FakeRuntime runtime,
      List<String>? paths,
    ) async {
      final model = TerminalViewModel(runtime);
      addTearDown(model.dispose);
      await t.pumpWidget(
        DesktopApp(
          localizationsDelegates: runtimeL10nDelegates,
          home: Row(
            children: [
              Draggable<DraggedFiles>(
                data: _Dragged(paths),
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: const SizedBox(width: 10, height: 10),
                child: const ColoredBox(
                  color: Color(0xff000000),
                  child: SizedBox(width: 100, height: 400),
                ),
              ),
              Expanded(child: TerminalPage(model: model)),
            ],
          ),
        ),
      );
      await t.pump();
      await t.pump();
      runtime.session.takeTyped();
      final mouse = await t.startGesture(
        const Offset(50, 200),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(const Offset(90, 200));
      await mouse.moveTo(const Offset(400, 200));
      await t.pump();
      return mouse;
    }

    const notShared =
        "Debian doesn't have this folder. Turn it on in Settings → Linux.";

    testWidgets('dropped on it type their paths', (t) async {
      final runtime = FakeRuntime();
      final mouse = await drag(t, runtime, ['/sd/a.txt', '/sd/My file']);
      expect(runtime.session.takeTyped(), isEmpty);
      await mouse.up();
      await t.pump();
      expect(runtime.session.takeTyped(), "/sd/a.txt '/sd/My file' ");
      expect(find.text(notShared), findsNothing);
      // It has the keyboard.
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(runtime.session.takeTyped(), '\r');
    });

    testWidgets('that Debian can\'t see say so, and type nothing', (t) async {
      final runtime = FakeRuntime(kind: RuntimeKind.debian)..hidden.add('/sd');
      final mouse = await drag(t, runtime, ['/root/a', '/sd/b']);
      // By the pointer, as Files may cover the rest.
      final note = t.getRect(find.text(notShared));
      expect(note.top, inInclusiveRange(200, 270));
      expect(note.center.dx, moreOrLessEquals(400, epsilon: 1));
      await mouse.moveTo(const Offset(700, 560));
      await t.pump();
      final low = t.getRect(find.text(notShared));
      expect(low.bottom, lessThan(560));
      expect(low.right, lessThan(800));
      await mouse.up();
      await t.pump();
      expect(find.text(notShared), findsNothing);
      expect(runtime.session.takeTyped(), isEmpty);
    });

    testWidgets('with no path on this device are left alone', (t) async {
      final runtime = FakeRuntime();
      final mouse = await drag(t, runtime, null);
      await mouse.up();
      await t.pump();
      expect(runtime.session.takeTyped(), isEmpty);
    });
  });
}

class _Dragged extends DraggedFiles {
  const _Dragged(this.paths) : super(const []);

  @override
  final List<String>? paths;
}
