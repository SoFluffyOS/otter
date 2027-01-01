import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';

void main() {
  var limited = true;
  var running = 0;
  late ProcessLimit limit;
  var heard = 0;

  setUp(() {
    limited = true;
    running = 4;
    heard = 0;
    limit = ProcessLimit(
      read: () async => limited,
      count: () async => running,
      openOptions: () async {},
    )..addListener(() => heard += 1);
  });

  testWidgets('it says when programs come near what Android allows', (t) async {
    limit.start();
    await t.pump();
    expect((limit.on, limit.near), (true, false));
    running = ProcessLimit.many;
    await t.pump(const Duration(seconds: 15));
    await t.pump();
    expect(limit.near, isTrue);
    expect(heard, 2);

    // The person turned the limit off.
    limited = false;
    await limit.check();
    expect((limit.on, limit.near), (false, false));
    limit.dispose();
    await t.pumpWidget(const SizedBox());
  });

  test('a program that Android killed is told from one that ended', () async {
    await limit.check();
    limit
      ..ended(0)
      ..ended(1)
      ..ended(137);
    expect(limit.killed, isFalse);
    limit.ended(-9);
    expect(limit.killed, isTrue);

    // Without the limit, it was for another reason.
    limited = false;
    await limit.check();
    expect(limit.killed, isFalse);
    limit.dispose();
  });
}
