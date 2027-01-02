import 'package:flutter_test/flutter_test.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

class Sink implements TouchpadSink {
  final log = <String>[];
  Offset moved = Offset.zero;
  Offset scrolled = Offset.zero;
  @override
  void move(double dx, double dy, Duration elapsed) => moved += Offset(dx, dy);
  @override
  void scroll(double dx, double dy) => scrolled += Offset(dx, dy);
  @override
  void click(PointerButton button) => log.add('click ${button.name}');
  @override
  void press(PointerButton button) => log.add('press ${button.name}');
  @override
  void release(PointerButton button) => log.add('release ${button.name}');
}

Duration ms(int n) => Duration(milliseconds: n);

void main() {
  late Sink sink;
  late TouchpadGestures pad;
  setUp(() {
    sink = Sink();
    pad = TouchpadGestures(sink);
  });
  tearDown(() => pad.dispose());

  testWidgets('one finger moves and a tap clicks', (t) async {
    pad.down(1, Offset.zero, ms(0));
    pad.moveTo(1, const Offset(30, 10), ms(40));
    pad.up(1, ms(80));
    expect(sink.moved, const Offset(30, 10));
    expect(sink.log, isEmpty, reason: 'a move is no tap');
    pad.down(1, const Offset(5, 5), ms(1000));
    pad.up(1, ms(1060));
    expect(sink.log, ['press primary']);
    await t.pump(ms(200));
    expect(sink.log, ['press primary', 'release primary']);
  });

  testWidgets('a touch in the dark moves, scrolls and clicks nothing', (
    t,
  ) async {
    pad.down(1, Offset.zero, ms(0), clicks: false);
    pad.up(1, ms(50));
    pad.down(1, Offset.zero, ms(1000), clicks: false);
    await t.pump(ms(600));
    pad.up(1, ms(1600));
    pad.down(1, Offset.zero, ms(2000), clicks: false);
    pad.down(2, Offset.zero, ms(2000), clicks: false);
    pad.up(2, ms(2040));
    pad.up(1, ms(2050));
    expect(sink.log, isEmpty);
    pad.down(1, Offset.zero, ms(3000), clicks: false);
    pad.moveTo(1, const Offset(30, 0), ms(3040));
    pad.up(1, ms(3080));
    expect(sink.moved, const Offset(30, 0));
    pad.down(1, Offset.zero, ms(4000));
    pad.up(1, ms(4050));
    await t.pump(ms(300));
    expect(sink.log, ['press primary', 'release primary']);
  });

  testWidgets('tap, then touch and slide, drags', (t) async {
    pad.down(1, Offset.zero, ms(0));
    pad.up(1, ms(50));
    await t.pump(ms(100));
    pad.down(1, Offset.zero, ms(150));
    pad.moveTo(1, const Offset(40, 0), ms(200));
    expect(pad.dragging, isTrue);
    await t.pump(ms(600));
    expect(sink.log, ['press primary'], reason: 'two are a double click');
    pad.up(1, ms(800));
    expect(sink.log, ['press primary', 'release primary']);
    expect(sink.moved, const Offset(40, 0));
  });

  testWidgets('two taps are a double click in one place', (t) async {
    pad.down(1, Offset.zero, ms(0));
    pad.up(1, ms(50));
    await t.pump(ms(100));
    pad.down(1, Offset.zero, ms(150));
    pad.moveTo(1, const Offset(4, 0), ms(170));
    pad.up(1, ms(200));
    await t.pump(ms(200));
    expect(sink.log, [
      'press primary',
      'release primary',
      'press primary',
      'release primary',
    ]);
    expect(sink.moved, Offset.zero);
  });

  testWidgets('no button stays down', (t) async {
    void tap() {
      sink.log.clear();
      pad.down(1, Offset.zero, ms(0));
      pad.up(1, ms(50));
    }

    tap();
    pad.down(1, Offset.zero, ms(100));
    pad.down(2, const Offset(40, 0), ms(110));
    expect(sink.log, [
      'press primary',
      'release primary',
    ], reason: 'two fingers scroll');
    pad.cancel(1);
    pad.cancel(2);

    tap();
    pad.down(1, Offset.zero, ms(100));
    pad.cancel(1);
    expect(sink.log, ['press primary', 'release primary']);

    tap();
    pad.dispose();
    expect(sink.log, ['press primary', 'release primary']);
  });

  testWidgets('two fingers scroll, tap right-clicks, three middle-click', (
    t,
  ) async {
    pad.down(1, Offset.zero, ms(0));
    pad.down(2, const Offset(40, 0), ms(5));
    pad.up(1, ms(60));
    pad.up(2, ms(62));
    expect(sink.log, ['click secondary']);

    pad.down(1, Offset.zero, ms(1000));
    pad.down(2, const Offset(40, 0), ms(1000));
    pad.moveTo(1, const Offset(0, 30), ms(1300));
    pad.moveTo(2, const Offset(40, 30), ms(1300));
    pad.up(1, ms(1400));
    pad.up(2, ms(1400));
    expect(sink.scrolled, const Offset(0, 30));
    expect(sink.log, ['click secondary'], reason: 'a scroll is no tap');

    for (final p in [1, 2, 3]) {
      pad.down(p, Offset(p * 20, 0), ms(3000));
    }
    for (final p in [1, 2, 3]) {
      pad.up(p, ms(3050));
    }
    expect(sink.log.last, 'click middle');
  });

  testWidgets('a hold right-clicks once, and lifting adds nothing', (t) async {
    pad.down(1, Offset.zero, ms(0));
    await t.pump(ms(600));
    expect(sink.log, ['click secondary']);
    pad.up(1, ms(700));
    expect(sink.log, ['click secondary']);
  });

  testWidgets('a two-finger flick keeps scrolling, then stops', (t) async {
    pad.down(1, Offset.zero, ms(0));
    pad.down(2, const Offset(40, 0), ms(0));
    for (var i = 1; i <= 5; i++) {
      pad.moveTo(1, Offset(0, i * 20.0), ms(i * 10));
      pad.moveTo(2, Offset(40, i * 20.0), ms(i * 10));
    }
    pad.up(1, ms(52));
    final atLift = sink.scrolled.dy;
    pad.up(2, ms(53));
    expect(pad.gliding, isTrue);
    await t.pump(ms(200));
    expect(sink.scrolled.dy, greaterThan(atLift));
    await t.pump(const Duration(seconds: 3));
    expect(pad.gliding, isFalse);
    pad.down(1, Offset.zero, ms(5000));
    expect(pad.gliding, isFalse, reason: 'a touch stops a glide');
    pad.up(1, ms(5050));
    await t.pump(ms(200));
  });

  testWidgets('without tap to click, a tap does nothing', (t) async {
    pad.tapToClick = false;
    pad.down(1, Offset.zero, ms(0));
    pad.up(1, ms(50));
    expect(sink.log, isEmpty);
  });
}
