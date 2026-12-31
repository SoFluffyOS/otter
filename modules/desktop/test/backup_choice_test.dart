import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';

class FakeBackup implements BackupBackend {
  FakeBackup({this.on = false});
  bool on;
  bool fail = false;

  @override
  Future<bool> read() async => on;

  @override
  Future<void> write({required bool on}) async {
    if (fail) throw Exception('No space');
    this.on = on;
  }
}

void main() {
  Future<BackupChoice> show(WidgetTester t, FakeBackup backend) async {
    final choice = BackupChoice(backend);
    addTearDown(choice.dispose);
    await choice.load();
    final section = backupSettingsSection(choice);
    await t.pumpWidget(
      DesktopApp(
        title: 'Test',
        localizationsDelegates: otterDesktopL10nDelegates,
        home: ListenableBuilder(
          listenable: section.listenable!,
          builder: (context, _) => Column(
            children: [
              for (final item in section.items()) item.builder(context),
            ],
          ),
        ),
      ),
    );
    return choice;
  }

  testWidgets('nothing is backed up until the person turns it on', (t) async {
    final backend = FakeBackup();
    final choice = await show(t, backend);
    expect(choice.on, isFalse);
    expect(find.textContaining('Google Account'), findsOneWidget);
    final size = t.getSize(find.byType(Column).first);

    await t.tap(find.text('Back up notes and settings'));
    await t.pumpAndSettle();
    expect(backend.on, isTrue);
    expect(choice.on, isTrue);
    expect(t.getSize(find.byType(Column).first), size);

    final [item] = backupSettingsSection(choice).items();
    expect(item.modified, isTrue);
    item.reset!();
    await t.pumpAndSettle();
    expect(backend.on, isFalse);
  });

  testWidgets('the switch shows what was kept', (t) async {
    final backend = FakeBackup(on: true)..fail = true;
    final choice = await show(t, backend);
    expect(choice.on, isTrue);
    await t.tap(find.text('Back up notes and settings'));
    await t.pumpAndSettle();
    expect(choice.on, isTrue, reason: 'Android still backs them up');
  });
}
