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
}
