import 'dart:ui' show Size;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_display/testing.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

void main() {
  test('quick moves go further than slow ones, at the chosen speed', () {
    const normal = PointerAcceleration();
    final (slowX, _) = normal.apply(2, 0, const Duration(milliseconds: 16));
    final (fastX, _) = normal.apply(40, 0, const Duration(milliseconds: 16));
    expect(slowX, 2);
    expect(fastX / 40, greaterThan(1.5));
    final (double halfX, _) = const PointerAcceleration(speed: .5)
        .apply(2, 0, const Duration(milliseconds: 16));
    expect(halfX, 1);
  });

  test('an edit is backspaces to the change, then the rest', () {
    expect(editBetween('hello', 'help'), (deleted: 2, inserted: 'p'));
    expect(editBetween('', 'hi'), (deleted: 0, inserted: 'hi'));
    expect(editBetween('a😀', 'a'), (deleted: 1, inserted: ''));
  });

  test('messages round-trip, and unknown ones are dropped', () {
    const messages = <MonitorMessage>[
      PointerMoved(1.5, -2),
      PointerScrolled(0, 3),
      ButtonPressed(PointerButton.primary),
      ButtonReleased(PointerButton.primary),
      ButtonClicked(PointerButton.secondary),
      TextTyped(deleted: 1, inserted: 'é'),
      KeyPressed(MonitorKey.enter),
      KeyChanged(KeyPhase.down, place: 0x70004, key: 0x61, character: 'a'),
      KeyChanged(KeyPhase.up, place: 0x70004, key: 0x61),
      CommandRequested('launcher'),
      MonitorState(width: 1280, height: 720, typing: true),
      PreferencesChanged(),
    ];
    for (final message in messages) {
      expect(
        MonitorMessage.decode(message.encode())?.toJson(),
        message.toJson(),
      );
    }
    expect(MonitorMessage.decode('{"t":"teleport"}'), isNull);
    expect(MonitorMessage.decode('not json'), isNull);
    expect(MonitorMessage.decode('{"t":"key","k":"hyper"}'), isNull);
    expect(MonitorMessage.decode('{"t":"stroke","e":"down"}'), isNull);
  });

  test('settings round-trip and odd values keep their defaults', () {
    const custom = MonitorSettings(
      darken: false,
      ownWallpaper: true,
      autoOpen: false,
      speed: 1.5,
      naturalScroll: false,
      tapToClick: false,
    );
    expect(MonitorSettings.decode(custom.encode()), custom);
    expect(
      MonitorSettings.decode('{"speed":7,"auto_open":"yes"}'),
      const MonitorSettings(),
    );
    expect(MonitorSettings.decode('[]'), const MonitorSettings());
  });

  testWidgets('quick moves go as one, other messages keep their order', (
    t,
  ) async {
    final phone = FakeDisplayService();
    final link = MonitorLink(phone);
    link
      ..send(const PointerMoved(1, 0))
      ..send(const PointerMoved(2, 3));
    expect(phone.sent, isEmpty);
    await t.pump(const Duration(milliseconds: 10));
    expect(phone.sent, [const PointerMoved(3, 3).encode()]);
    link
      ..send(const PointerMoved(1, 1))
      ..send(const ButtonClicked(PointerButton.primary));
    expect(phone.sent.skip(1), [
      const PointerMoved(1, 1).encode(),
      const ButtonClicked(PointerButton.primary).encode(),
    ]);
  });

  test('the pointer stays on the monitor and makes mouse events', () {
    final events = <PointerEvent>[];
    final pointer = RemotePointer(dispatch: events.add)
      ..bounds = const Size(800, 600);
    pointer.moveBy(-2000, 10);
    expect(pointer.position, const Offset(0, 310));
    expect(events.first, isA<PointerAddedEvent>());
    expect(events.last, isA<PointerHoverEvent>());
    pointer.press(PointerButton.primary);
    pointer.moveBy(10, 0);
    pointer.release(PointerButton.primary);
    expect(events.whereType<PointerDownEvent>().single.buttons, kPrimaryButton);
    expect(events.whereType<PointerMoveEvent>().single.buttons, kPrimaryButton);
    expect(events.last, isA<PointerUpEvent>());
    pointer.click(PointerButton.secondary);
    expect(
      events.whereType<PointerDownEvent>().last.buttons,
      kSecondaryMouseButton,
    );
    pointer.bounds = const Size(5, 5);
    expect(pointer.position, const Offset(4, 4));
    // A game that holds the mouse hears of movements past the edge.
    pointer
      ..held = true
      ..moveBy(30, -7);
    expect(pointer.position, const Offset(4, 4));
    expect(events.last.delta, const Offset(30, -7));
    expect(events.last.position, const Offset(4, 4));
    pointer.held = false;
    pointer.press(PointerButton.primary);
    pointer.dispose();
    expect(events.reversed.take(2).map((e) => e.runtimeType), [
      PointerRemovedEvent,
      PointerUpEvent,
    ]);
  });
}
