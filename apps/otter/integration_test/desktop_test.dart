import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';

import '../test/support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('edit, browse, restore a draft and customize the launcher', (
    t,
  ) async {
    // Probe the platform adapter without writing the user's preferences.
    final storage = await DesktopStorage.open(PlatformPreferences());
    expect(storage.state, StorageState.ready);
    storage.dispose();

    await t.pumpWidget(OtterApp(storage: DesktopStorage.temporary()));
    await t.pumpAndSettle();
    final model = t.widget<OtterDesktop>(find.byType(OtterDesktop)).model;
    final desktop = model.controller;
    final original = desktop.active!;
    expect(original.app.id, DesktopViewModel.notes);

    Future<void> tap(Finder target) async {
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> chord(LogicalKeyboardKey key, {bool shift = true}) async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      if (shift) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(key);
      if (shift) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
    }

    const draft = 'Remember the tide table';
    await t.enterText(find.byType(EditableText), draft);
    await t.pumpAndSettle();
    await chord(LogicalKeyboardKey.digit2);
    expect(original.minimized, isTrue);
    await tap(findTooltip('Notes · ${original.id.value}'));
    expect(find.text(draft), findsOneWidget);

    await chord(LogicalKeyboardKey.keyL);
    expect(find.text('Search apps'), findsOneWidget);
    await t.enterText(find.byType(EditableText).last, 'Files');
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(desktop.active?.app.id, DesktopViewModel.files);
    await tap(find.text('Documents'));
    await tap(find.text('Ideas.txt'));
    await tap(find.text('Edit a copy'));
    expect(desktop.active?.id, isNot(original.id));
    expect(find.byType(DesktopTextEditor), findsNWidgets(2));
    final copy = t.widget<EditableText>(find.byType(EditableText).last);
    expect(copy.controller.text, contains('Ideas for a quieter morning'));

    await chord(LogicalKeyboardKey.comma, shift: false);
    expect(desktop.active?.app.id, DesktopViewModel.settings);
    await chord(LogicalKeyboardKey.keyF, shift: false);
    final search = find.descendant(
      of: find.byType(DesktopSettings),
      matching: find.byType(EditableText),
    );
    expect(t.widget<EditableText>(search).focusNode.hasFocus, isTrue);
    await t.enterText(search, 'show launcher');
    await t.pumpAndSettle();
    await tap(find.text('Show launcher'));
    await chord(LogicalKeyboardKey.digit4);
    await tap(find.text('Apply'));
    expect(
      model.preferences.keymap.binding(DesktopCommand.launcher),
      'ctrl+shift+4',
    );
    await chord(LogicalKeyboardKey.keyK);
    expect(find.byType(DesktopSettings), findsNothing);
    await chord(LogicalKeyboardKey.digit4);
    expect(find.text('Search apps'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text(draft), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
