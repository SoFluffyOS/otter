import 'package:otter/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Otter boots directly into the local desktop', (t) async {
    await t.binding.setSurfaceSize(const Size(412, 840));
    addTearDown(() => t.binding.setSurfaceSize(null));
    app.main();
    await t.pumpAndSettle();
    expect(find.text('Otter'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Hello Otter');
    await t.binding.setSurfaceSize(const Size(412, 354));
    await t.pumpAndSettle();
    expect(find.text('Hello Otter'), findsOneWidget);
    expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
  });
}
