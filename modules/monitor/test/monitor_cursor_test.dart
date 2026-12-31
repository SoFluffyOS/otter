import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_monitor/ui/widgets/monitor_cursor.dart';

void main() {
  PointerShape? shown(WidgetTester t) => t
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<PointerPainter>()
      .firstOrNull
      ?.shape;

  testWidgets('the pointer has the shape what is under it asks for', (t) async {
    final program = ValueNotifier<MouseCursor>(SystemMouseCursors.text);
    final at = ValueNotifier<Offset?>(null);
    addTearDown(program.dispose);
    addTearDown(at.dispose);
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              width: 100,
              height: 100,
              child: ValueListenableBuilder(
                valueListenable: program,
                // Whatever defers leaves it to what is behind.
                builder: (context, cursor, _) => MouseRegion(
                  cursor: cursor,
                  child: const MouseRegion(child: SizedBox.expand()),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: at,
              builder: (context, at, _) => MonitorCursor(position: at),
            ),
          ],
        ),
      ),
    );
    expect(shown(t), isNull, reason: 'nobody has moved it yet');

    Future<void> move(Offset to) async {
      at.value = to;
      await t.pump();
      await t.pump();
    }

    await move(const Offset(200, 200));
    expect(shown(t), PointerShape.arrow);
    await move(const Offset(50, 50));
    expect(shown(t), PointerShape.text);

    // A program changes its mind while the pointer rests.
    program.value = SystemMouseCursors.resizeUpLeft;
    await t.pump();
    await t.pump();
    expect(shown(t), PointerShape.sizeFalling);

    // It draws a pointer of its own: two would show.
    program.value = SystemMouseCursors.none;
    await t.pump();
    await t.pump();
    expect(shown(t), isNull);
    await move(const Offset(200, 200));
    expect(shown(t), PointerShape.arrow);

    expect(t.binding.hasScheduledFrame, isFalse, reason: 'looking is free');
  });
}
