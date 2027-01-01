import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';

void main() {
  testWidgets('the device keeps its screen on while a program asks', (t) async {
    const channel = MethodChannel('dev.sofluffy.otter/screen');
    final messenger = t.binding.defaultBinaryMessenger;
    final told = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      told.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final wanted = ValueNotifier(false);
    final screen = ScreenOn(wanted);
    wanted.value = true;
    expect(told, [false, true]);

    // The desktop moves to a monitor.
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('attached')),
      null,
    );
    expect(told, [false, true, true]);
    screen.dispose();
    expect(told.last, isFalse);
  });
}
