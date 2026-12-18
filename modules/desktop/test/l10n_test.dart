import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_desktop/ui/widgets/otter_tray.dart';

void main() {
  testWidgets('app names and the tray follow the language on screen', (
    t,
  ) async {
    final model = DesktopViewModel(
      DesktopStorage.temporary(),
      clock: () => DateTime(2026, 12, 18, 9),
    );
    addTearDown(model.dispose);
    Future<void> show(String language) async {
      await t.pumpWidget(
        DesktopApp(
          language: language,
          localizationsDelegates: otterDesktopL10nDelegates,
          home: Center(child: OtterTray(model: model)),
        ),
      );
      await t.pumpAndSettle();
    }

    // A window opened in English, before the switch.
    model.controller.open(DesktopViewModel.settings);
    await show('vi');
    expect(
      model.controller.windows.single.app.title,
      'Cài đặt',
      reason: 'an open window follows the language',
    );
    expect(
      model.applications.map((app) => app.title),
      containsAll(['Tệp', 'Ghi chú', 'Cài đặt']),
    );
    expect(
      find.bySemanticsLabel('Otter. Cài đặt chỉ giữ trong phiên này'),
      findsOneWidget,
    );
    // A notice keeps the language it was posted in.
    expect(
      model.notifications.notifications.single.lines.single.title,
      'Settings last until you close Otter',
    );

    await show('en');
    expect(
      model.applications.map((app) => app.title),
      containsAll(['Files', 'Notes', 'Settings']),
    );
    expect(
      find.bySemanticsLabel('Otter. Settings apply to this session only'),
      findsOneWidget,
    );
  });
}
