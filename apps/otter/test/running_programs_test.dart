import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';

void main() {
  const channel = MethodChannel('dev.sofluffy.otter/running');

  testWidgets('what runs goes on while the person is away, until it ends', (
    t,
  ) async {
    final messenger = t.binding.defaultBinaryMessenger;
    final told = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      told.add([call.method, ?(call.arguments as Map?)?['title']].join(': '));
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> phone(String says) => messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(says)),
      null,
    );
    var runs = false;
    final programs = RunningPrograms(() => runs);

    // An idle prompt is nothing to keep.
    await phone('left');
    await phone('back');
    await t.pump(RunningPrograms.pace);
    expect(told, ['end']);
    told.clear();

    runs = true;
    await phone('left');
    await t.pump(RunningPrograms.pace * 3);
    expect(told, ['keep: Your programs keep running']);
    // Back in Otter, Android hides the notification itself.
    await phone('back');
    runs = false;
    await t.pump(RunningPrograms.pace);
    expect(told, hasLength(1));

    runs = true;
    await phone('left');
    runs = false;
    await t.pump(RunningPrograms.pace);
    expect(told.skip(1), ['keep: Your programs keep running', 'end']);
    await t.pump(RunningPrograms.pace * 2);
    expect(told, hasLength(3));
    programs.dispose();
  });
}
