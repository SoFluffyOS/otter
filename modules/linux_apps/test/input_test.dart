import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_input');
    final keymap = File('${dir.path}/keymap.xkb')
      ..writeAsBytesSync([...'xkb_keymap {};'.codeUnits, 0]);
    server = WaylandServer();
    compositor = LinuxCompositor(server, keymap: keymap);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    dir.deleteSync(recursive: true);
  });

  /// A program with a toplevel showing a 64 × 64 picture, a pointer (10)
  /// and a keyboard (11).
  Program connect() {
    final program = Program(server);
    openToplevel(program, 'Typing');
    drawPicture(
      program,
      File('${dir.path}/pool'),
      surface: 6,
      pool: 30,
      buffer: 31,
    );
    return program
      ..bind('wl_seat', 7, 9)
      ..request(9, WlSeat.iface, 0, [10])
      ..request(9, WlSeat.iface, 1, [11]);
  }

  test('the seat offers a pointer, a keyboard with the keymap, and touch', () {
    final program = connect();
    expect(program.failed, isFalse);
    expect(program.count(9, 0), 1, reason: 'capabilities');
    expect(program.count(11, 0), 1, reason: 'the keymap');
    expect(program.count(11, 5), 1, reason: 'repeat info');
  });

  test('the pointer enters, moves and clicks in the window', () {
    final program = connect();
    final window = compositor.windows.single
      ..pointerMove(10, 20)
      ..pointerMove(11, 21)
      ..pointerButton(linuxLeftButton, pressed: true)
      ..pointerButton(linuxLeftButton, pressed: false)
      ..scroll(0, 15);
    expect(program.count(10, 0), 1, reason: 'one enter');
    expect(program.count(10, 2), 1, reason: 'the enter has the first place');
    expect(program.count(10, 3), 2, reason: 'press and release');
    expect(program.count(10, 4), 1, reason: 'one scroll');
    window.pointerLeave();
    expect(program.count(10, 1), 1, reason: 'leave');
    window.pointerMove(100, 100);
    expect(program.count(10, 0), 1, reason: 'no enter outside the picture');
    expect(program.failed, isFalse);
  });

  test('fingers go as touches to a program that takes them, and stay '
      'with the surface they went down on', () {
    final program = connect();
    final window = compositor.windows.single;
    expect(window.takesTouch, isFalse);
    program.request(9, WlSeat.iface, 2, [12]);
    expect(window.takesTouch, isTrue);

    window
      ..touchDown(1, 10, 20)
      ..touchMove(1, 90, 90)
      ..touchUp(1);
    List<Object?> args(int opcode) => decodeArgs(
      WlTouch.iface.events[opcode].args,
      program.events
          .lastWhere((e) => e.objectId == 12 && e.opcode == opcode)
          .body,
      [],
    );
    expect(program.count(12, 0), 1, reason: 'down');
    expect(args(0).sublist(3), [1, 10.0, 20.0]);
    expect(args(2).sublist(1), [
      1,
      90.0,
      90.0,
    ], reason: 'outside the picture, still its surface');
    expect(program.count(12, 1), 1, reason: 'up');
    expect(program.count(12, 3), 3, reason: 'a frame after each');
    expect(program.count(10, 3), 0, reason: 'no pointer buttons');

    window
      ..touchDown(2, 5, 5)
      ..touchDown(3, 6, 6)
      ..touchCancel(2)
      ..touchMove(3, 7, 7);
    expect(program.count(12, 4), 1, reason: 'cancel');
    expect(program.count(12, 2), 1, reason: 'cancel drops every finger');
    window.touchDown(4, 100, 100);
    expect(program.count(12, 0), 3, reason: 'no down outside the picture');
    expect(program.failed, isFalse);
  });

  test('keys go to the focused window, with Shift in the modifiers', () {
    final program = connect();
    final window = compositor.windows.single
      ..key(42, pressed: true) // Shift
      ..key(30, pressed: true) // A
      ..key(30, pressed: false)
      ..key(42, pressed: false);
    expect(program.count(11, 1), 1, reason: 'the keyboard entered once');
    expect(program.count(11, 3), 4, reason: 'four keys');
    final modifiers = [
      for (final event in program.events)
        if (event.objectId == 11 && event.opcode == 4)
          decodeArgs(WlKeyboard.iface.events[4].args, event.body, [])[1],
    ];
    expect(modifiers, [0, 1, 0], reason: 'on entering, Shift down, Shift up');
    expect(window.closed, isFalse);
  });

  test('text goes as the keys that type it to a program without text '
      'input', () {
    final program = connect();
    compositor.windows.single.editText(commit: 'Hi!Đế漢');
    final keys = [
      for (final event in program.events)
        if (event.objectId == 11 && event.opcode == 3)
          decodeArgs(
            WlKeyboard.iface.events[3].args,
            event.body,
            [],
          ).sublist(2),
    ];
    // Shift H, i, Shift 1, Shift đ, ế; 漢 has no key.
    expect(keys, [
      [42, 1],
      [35, 1],
      [35, 0],
      [42, 0],
      [23, 1],
      [23, 0],
      [42, 1],
      [2, 1],
      [2, 0],
      [42, 0],
      [42, 1],
      [241, 1],
      [241, 0],
      [42, 0],
      [184, 1],
      [184, 0],
    ]);
  });

  test('characters map to the keys that type them', () {
    expect(linuxKeyFor('a'.runes.single), (code: 30, shift: false));
    expect(linuxKeyFor('Z'.runes.single), (code: 44, shift: true));
    expect(linuxKeyFor('?'.runes.single), (code: 53, shift: true));
    expect(linuxKeyFor(' '.runes.single), (code: 57, shift: false));
    expect(linuxKeyFor('ơ'.runes.single), (code: 214, shift: false));
    expect(linuxKeyFor('漢'.runes.single), isNull);
  });

  test('without a keymap, the seat offers no keyboard', () {
    final bare = WaylandServer();
    final plain = LinuxCompositor(bare);
    addTearDown(() {
      bare.close();
      plain.dispose();
    });
    final program = Program(bare)
      ..request(1, WlDisplay.iface, 1, [2])
      ..bind('wl_seat', 7, 3);
    final [capabilities as int] = decodeArgs(
      WlSeat.iface.events[0].args,
      program.events.firstWhere((e) => e.objectId == 3).body,
      [],
    );
    expect(capabilities, WlSeatCapability.pointer | WlSeatCapability.touch);
  });

  test('keys map from USB HID to Linux codes', () {
    expect(linuxKeyCode(PhysicalKeyboardKey.keyA.usbHidUsage), 30);
    expect(linuxKeyCode(PhysicalKeyboardKey.enter.usbHidUsage), 28);
    expect(linuxKeyCode(PhysicalKeyboardKey.shiftLeft.usbHidUsage), 42);
    expect(linuxKeyCode(PhysicalKeyboardKey.arrowUp.usbHidUsage), 103);
    expect(linuxKeyCode(PhysicalKeyboardKey.f12.usbHidUsage), 88);
    expect(linuxKeyCode(PhysicalKeyboardKey.fn.usbHidUsage), isNull);
  });
}
