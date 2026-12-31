import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

void main() {
  late RemoteKeyboard keyboard;
  late TextEditingController text;
  late FocusNode focus;

  Future<void> field(WidgetTester t, {bool multiline = false}) async {
    keyboard = RemoteKeyboard()..install();
    addTearDown(keyboard.dispose);
    text = TextEditingController();
    addTearDown(text.dispose);
    focus = FocusNode();
    addTearDown(focus.dispose);
    await t.pumpWidget(
      WidgetsApp(
        color: const Color(0xff000000),
        builder: (context, _) => Center(
          child: EditableText(
            controller: text,
            focusNode: focus,
            style: const TextStyle(fontSize: 14),
            cursorColor: const Color(0xff000000),
            backgroundCursorColor: const Color(0xff888888),
            keyboardType: multiline
                ? TextInputType.multiline
                : TextInputType.text,
            maxLines: multiline ? null : 1,
          ),
        ),
      ),
    );
    focus.requestFocus();
    await t.pump();
  }

  testWidgets('typing from the phone lands in the focused field', (t) async {
    await field(t);
    expect(keyboard.typing, isTrue);
    keyboard.type(deleted: 0, inserted: 'Hellp');
    await t.pump();
    keyboard.type(deleted: 1, inserted: 'o 😀');
    await t.pump();
    expect(text.text, 'Hello 😀');
    keyboard.type(deleted: 1, inserted: '');
    await t.pump();
    expect(text.text, 'Hello ');
    keyboard.press(MonitorKey.left);
    await t.pump();
    keyboard.press(MonitorKey.backspace);
    await t.pump();
    expect(text.text, 'Hell ');
    keyboard.press(MonitorKey.selectAll);
    await t.pump();
    keyboard.type(deleted: 1, inserted: 'Hi');
    await t.pump();
    expect(text.text, 'Hi');
    focus.unfocus();
    await t.pump();
    expect(keyboard.typing, isFalse);
  });

  testWidgets('Enter starts a new line in a note', (t) async {
    await field(t, multiline: true);
    keyboard.type(deleted: 0, inserted: 'a');
    keyboard.press(MonitorKey.enter);
    keyboard.type(deleted: 0, inserted: 'b');
    await t.pump();
    expect(text.text, 'a\nb');
  });

  testWidgets('a program without a field gets the keys, each by what it '
      'means', (t) async {
    keyboard = RemoteKeyboard()..install();
    addTearDown(keyboard.dispose);
    focus = FocusNode();
    addTearDown(focus.dispose);
    final got = <String>[];
    await t.pumpWidget(
      Focus(
        focusNode: focus,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent) {
            final keys = HardwareKeyboard.instance;
            got.add(
              [
                if (keys.isControlPressed) 'Ctrl',
                if (keys.isShiftPressed) 'Shift',
                event.character ?? event.logicalKey.keyLabel,
              ].join('+'),
            );
          }
          return KeyEventResult.handled;
        },
        child: const SizedBox(),
      ),
    );
    focus.requestFocus();
    await t.pump();
    expect(keyboard.typing, isFalse);
    // Telex: "as" becomes "á".
    keyboard
      ..type(deleted: 0, inserted: 'Ga')
      ..type(deleted: 1, inserted: 'á')
      ..press(MonitorKey.enter)
      ..press(MonitorKey.up)
      ..press(MonitorKey.shiftTab)
      ..press(MonitorKey.copy);
    expect(got, [
      'G',
      'a',
      'Backspace',
      'á',
      'Enter',
      'Arrow Up',
      'Shift+Shift Left',
      'Shift+Tab',
      'Ctrl+Control Left',
      'Ctrl+C',
    ]);
    expect(HardwareKeyboard.instance.logicalKeysPressed, isEmpty);
  });

  testWidgets('in a terminal the arrows are keys, and Copy never stops the '
      'program', (t) async {
    keyboard = RemoteKeyboard()..install();
    addTearDown(keyboard.dispose);
    focus = FocusNode();
    addTearDown(focus.dispose);
    final client = _Client();
    final got = <LogicalKeyboardKey>[];
    await t.pumpWidget(
      Focus(
        focusNode: focus,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent) got.add(event.logicalKey);
          return KeyEventResult.handled;
        },
        child: const SizedBox(),
      ),
    );
    focus.requestFocus();
    await t.pump();
    final connection = TextInput.attach(client, const TextInputConfiguration());
    addTearDown(connection.close);
    expect(keyboard.typing, isTrue);
    keyboard
      ..press(MonitorKey.up)
      ..press(MonitorKey.copy);
    expect(got, [LogicalKeyboardKey.arrowUp]);
  });
}

class _Client extends Fake with TextInputClient {}
