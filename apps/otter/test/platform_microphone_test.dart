import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_desktop/otter_desktop.dart';

void main() {
  const channel = MethodChannel('dev.sofluffy.otter/microphone');

  Future<void> say(
    WidgetTester t, {
    required bool listening,
    bool allowed = true,
  }) => t.binding.defaultBinaryMessenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(
      MethodCall('listening', {'on': listening, 'allowed': allowed}),
    ),
    (_) {},
  );

  testWidgets('a notification says that a Linux program records, for as long '
      'as it does', (t) async {
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      OtterApp(
        storage: DesktopStorage.temporary(),
        microphone: PlatformMicrophone(),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await t.pumpAndSettle();
    final notice = find.text('A Linux program is using the microphone');
    expect(notice, findsNothing);
    await say(t, listening: true);
    await t.pumpAndSettle();
    expect(notice, findsOneWidget);
    await say(t, listening: false);
    await t.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets('a permission that is gone is asked for again', (t) async {
    var refused = 0;
    final microphone = PlatformMicrophone()..onRefused = () => refused += 1;
    addTearDown(microphone.dispose);
    await say(t, listening: true);
    expect(refused, 0);
    await say(t, listening: false);
    await say(t, listening: true, allowed: false);
    expect(refused, 1);
  });

  testWidgets('Android is asked, and told where the pipe is', (t) async {
    final calls = <MethodCall>[];
    final messenger = t.binding.defaultBinaryMessenger;
    const permissions = MethodChannel('dev.sofluffy.otter/permissions');
    for (final each in [channel, permissions]) {
      messenger.setMockMethodCallHandler(each, (call) async {
        calls.add(call);
        return call.method == 'microphone' ? true : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(each, null));
    }
    final microphone = PlatformMicrophone();
    expect(await microphone.ask(), isTrue);
    await microphone.open('/device/run/otter-microphone');
    await microphone.close();
    microphone.dispose();
    expect(calls.map((call) => call.method), ['microphone', 'open', 'close']);
    expect(
      calls[1].arguments,
      allOf(
        containsPair('path', '/device/run/otter-microphone'),
        containsPair('rate', 48000),
      ),
    );
  });
}
