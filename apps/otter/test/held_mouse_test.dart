import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_monitor/otter_monitor.dart';

void main() {
  testWidgets('a mouse that a game holds only tells its movements', (t) async {
    const channel = MethodChannel('dev.sofluffy.otter/mouse');
    final messenger = t.binding.defaultBinaryMessenger;
    final holds = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      holds.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> say(String method, List<Object> arguments) =>
        messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, arguments)),
          null,
        );

    final held = ValueNotifier(false);
    final events = <PointerEvent>[];
    final mouse = HeldMouse(held, pointer: RemotePointer(dispatch: events.add));
    // Where the person's own mouse is when the game takes it.
    await t.tapAt(const Offset(70, 80), kind: PointerDeviceKind.mouse);
    await say('moved', [5.0, 5.0, 0]);
    expect(events, isEmpty);

    held.value = true;
    await say('moved', [900.0, -2.5, 0]);
    expect(events.last.position, const Offset(70, 80));
    expect(events.last.delta, const Offset(900, -2.5));
    await say('moved', [0.0, 0.0, kPrimaryButton | kSecondaryButton]);
    expect(events.last.buttons, kPrimaryButton | kSecondaryButton);
    await say('scrolled', [0.0, 1.0]);
    expect((events.last as PointerScrollEvent).scrollDelta.dy, isNegative);

    // The desktop moves to a monitor.
    await say('attached', []);
    expect(events.last, isA<PointerScrollEvent>());

    await say('moved', [0.0, 0.0, kPrimaryButton]);
    await say('side', [kBackMouseButton, true]);
    expect(events.last.buttons, kPrimaryButton | kBackMouseButton);
    await say('side', [kBackMouseButton, false]);
    expect(events.last.buttons, kPrimaryButton);

    // It lets go with a button down, and nothing stays under the pointer.
    held.value = false;
    expect(events[events.length - 2], isA<PointerUpEvent>());
    expect(events.last, isA<PointerRemovedEvent>());
    expect(holds, [false, true, true, false]);
    mouse.dispose();
    held.dispose();
  });

  testWidgets('the buttons at a mouse\'s side press what it points at', (
    t,
  ) async {
    const channel = MethodChannel('dev.sofluffy.otter/mouse');
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> side(int button, {required bool pressed}) =>
        messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall('side', [button, pressed])),
          null,
        );

    final held = ValueNotifier(false);
    final events = <PointerEvent>[];
    final mouse = HeldMouse(held, pointer: RemotePointer(dispatch: events.add));
    await side(kBackMouseButton, pressed: true);
    expect(events, isEmpty, reason: 'nobody knows where the mouse is');
    await t.tapAt(const Offset(70, 80), kind: PointerDeviceKind.mouse);
    for (final button in [kBackMouseButton, kForwardMouseButton]) {
      events.clear();
      await side(button, pressed: true);
      await side(button, pressed: false);
      expect(events, [
        isA<PointerAddedEvent>(),
        isA<PointerDownEvent>()
            .having((e) => e.buttons, 'buttons', button)
            .having((e) => e.position, 'position', const Offset(70, 80)),
        isA<PointerUpEvent>(),
        isA<PointerRemovedEvent>(),
      ]);
    }
    // Not in the middle of a drag.
    events.clear();
    final drag = await t.startGesture(
      const Offset(70, 80),
      kind: PointerDeviceKind.mouse,
    );
    await side(kBackMouseButton, pressed: true);
    await side(kBackMouseButton, pressed: false);
    await drag.up();
    expect(events, isEmpty);
    mouse.dispose();
    held.dispose();
  });
}
