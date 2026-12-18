import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';

import 'fake_runtime.dart';

void main() {
  Future<TerminalViewModel> mount(WidgetTester t, LinuxRuntime runtime) async {
    final model = TerminalViewModel(runtime);
    addTearDown(model.dispose);
    await t.pumpWidget(
      DesktopApp(
        localizationsDelegates: runtimeL10nDelegates,
        home: TerminalPage(model: model, title: ValueNotifier('')),
      ),
    );
    await t.pumpAndSettle();
    return model;
  }

  testWidgets('a typed command runs and its output shows', (t) async {
    await mount(
      t,
      FakeRuntime(
        script: {
          'uname': ([(text: 'Linux', error: false, partial: false)], 0),
          'false': (const [], 1),
        },
      ),
    );
    expect(find.textContaining('Commands run with test tools'), findsOneWidget);
    await t.enterText(find.byType(EditableText), 'uname');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('Linux'), findsOneWidget);
    await t.enterText(find.byType(EditableText), 'false');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('Ended with code 1'), findsOneWidget);

    // Up brings back the last command.
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pumpAndSettle();
    expect(
      t.widget<EditableText>(find.byType(EditableText)).controller.text,
      'false',
    );
  });

  testWidgets('Stop ends a long command', (t) async {
    final runtime = FakeRuntime();
    final model = await mount(t, runtime);
    await t.enterText(find.byType(EditableText), 'sleep 100');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(model.running, isTrue);
    await t.tap(find.bySemanticsLabel('Stop (Ctrl+C)'));
    await t.pumpAndSettle();
    expect(model.running, isFalse);
    expect(find.text('Stopped'), findsOneWidget);
  });

  testWidgets('a browser explains why there is no terminal', (t) async {
    await mount(t, const UnavailableRuntime());
    expect(
      find.textContaining('A browser can\'t run commands'),
      findsOneWidget,
    );
    expect(find.byType(EditableText), findsNothing);
  });
}
