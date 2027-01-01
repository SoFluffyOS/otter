import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program game;

  /// A game with a picture of 64 × 64, a pointer (10) and how far it moves
  /// (20), which asks to hold it by 21.
  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_hold');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    game = Program(server);
    openToplevel(game, 'Game');
    drawPicture(
      game,
      File('${dir.path}/pool'),
      surface: 6,
      pool: 30,
      buffer: 31,
    );
    game
      ..bind('wl_seat', 7, 9)
      ..request(9, WlSeat.iface, 0, [10])
      ..bind('zwp_relative_pointer_manager_v1', 1, 18)
      ..request(18, ZwpRelativePointerManagerV1.iface, 1, [20, 10])
      ..bind('zwp_pointer_constraints_v1', 1, 19);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    dir.deleteSync(recursive: true);
  });

  const lock = 1, confine = 2;
  void ask(int request, int id, int lifetime) => game.request(
    19,
    ZwpPointerConstraintsV1.iface,
    request,
    [id, 6, 10, null, lifetime],
  );

  /// How far the game was last told the mouse went.
  (double, double) moved() {
    final event = game.events.lastWhere((e) => e.objectId == 20);
    final args = decodeArgs(
      ZwpRelativePointerV1.iface.events[0].args,
      event.body,
      [],
    );
    return (args[2]! as double, args[3]! as double);
  }

  test('a game holds the mouse while the person is in it', () {
    final window = compositor.windows.single..pointerMove(10, 10);
    ask(lock, 21, ZwpPointerConstraintsV1Lifetime.persistent);
    expect(compositor.mouseHeld.value, isFalse, reason: 'not in it yet');
    window.focus();
    expect(compositor.mouseHeld.value, isTrue);
    expect(game.count(21, 0), 1, reason: 'locked');

    // Past the window's edge, and the pointer stays.
    window
      ..pointerMove(10, 10, dx: 300, dy: -2.5)
      ..pointerLeave();
    expect(moved(), (300, -2.5));
    expect(game.count(10, 2), 0, reason: 'it is nowhere else');
    expect(game.count(10, 1), 0, reason: 'it did not leave');
    window.pointerButton(linuxLeftButton, pressed: true);
    expect(game.count(10, 3), 1);

    // The launcher opens, and closes.
    window.letGo();
    expect(compositor.mouseHeld.value, isFalse);
    expect(game.count(21, 1), 1, reason: 'unlocked');
    window.focus();
    expect(compositor.mouseHeld.value, isTrue);

    // The game's menu.
    game.request(21, ZwpLockedPointerV1.iface, 0, []);
    expect(compositor.mouseHeld.value, isFalse);
    window.pointerMove(12, 11, dx: 2, dy: 1);
    expect(game.count(10, 2), 1);
    expect(moved(), (2, 1), reason: 'it still hears how far');
    expect(game.failed, isFalse);
  });

  test('a hold for one time doesn\'t come back', () {
    final window = compositor.windows.single
      ..focus()
      ..pointerMove(10, 10);
    ask(lock, 21, ZwpPointerConstraintsV1Lifetime.oneshot);
    expect(compositor.mouseHeld.value, isTrue);
    window
      ..letGo()
      ..focus();
    expect(compositor.mouseHeld.value, isFalse);
    expect(game.count(21, 0), 1);
  });

  test('a window that closes lets go of the mouse', () {
    compositor.windows.single
      ..focus()
      ..pointerMove(10, 10);
    ask(lock, 21, ZwpPointerConstraintsV1Lifetime.persistent);
    game.request(8, XdgToplevel.iface, 0, []);
    expect(compositor.mouseHeld.value, isFalse);
  });

  test('a pointer kept inside isn\'t held, and a second wish is an error', () {
    final window = compositor.windows.single
      ..focus()
      ..pointerMove(10, 10);
    ask(confine, 21, ZwpPointerConstraintsV1Lifetime.persistent);
    expect(game.count(21, 0), 1, reason: 'confined');
    expect(compositor.mouseHeld.value, isFalse);
    window.pointerLeave();
    expect(game.count(21, 1), 1, reason: 'unconfined');
    expect(game.failed, isFalse);
    ask(lock, 22, ZwpPointerConstraintsV1Lifetime.persistent);
    expect(game.failed, isTrue);
  });

  testWidgets('the window tells the game how far the mouse went', (t) async {
    final apps = LinuxApps(compositor);
    final controller = DesktopController(apps);
    apps.attach(controller);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
    });
    final window = compositor.windows.single;
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.pump();
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await t.sendEventToBinding(mouse.hover(const Offset(20, 20)));
    window.focus();
    ask(lock, 21, ZwpPointerConstraintsV1Lifetime.persistent);
    expect(compositor.mouseHeld.value, isTrue);
    await t.sendEventToBinding(
      const PointerHoverEvent(
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: Offset(20, 20),
        delta: Offset(0, 500),
      ),
    );
    expect(moved(), (0, 500));
  });
}
