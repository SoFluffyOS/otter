import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_pen');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a pool open until the server lets it go.
    }
  });

  /// A program with a 64 × 64 window, which knows pens if [pens] is true.
  Program open({bool pens = true}) {
    final program = Program(server);
    openToplevel(program, 'Painting');
    drawPicture(
      program,
      File('${dir.path}/pool'),
      surface: 6,
      pool: 30,
      buffer: 31,
    );
    program
      ..bind('wl_seat', 7, 9)
      ..request(9, WlSeat.iface, 0, [10]);
    if (pens) {
      program
        ..bind('zwp_tablet_manager_v2', 1, 50)
        ..request(50, ZwpTabletManagerV2.iface, 0, [51, 9]);
    }
    return program;
  }

  List<Object?> args(Interface iface, RawMessage event) =>
      decodeArgs(iface.events[event.opcode].args, event.body, []);

  /// The pen and its eraser, as [program] heard of them.
  List<int> tools(Program program) => [
    for (final event in program.events)
      if (event.objectId == 51 && event.opcode == 1)
        args(ZwpTabletSeatV2.iface, event).single! as int,
  ];

  /// What [program] heard from the tool [id] since it was last cleared,
  /// without serials and times.
  List<String> heard(Program program, int id) => [
    for (final event in program.events)
      if (event.objectId == id)
        switch ((
          ZwpTabletToolV2.iface.events[event.opcode].name,
          args(ZwpTabletToolV2.iface, event),
        )) {
          (final name && ('down' || 'frame' || 'proximity_in'), _) => name,
          ('button', [_, final button, final state]) => 'button $button $state',
          (final name, final args) => [name, ...args].join(' '),
        },
  ];

  test('a program that knows pens has one with pressure and tilt, and an '
      'eraser', () {
    final program = open();
    final [pen, eraser] = tools(program);
    expect(heard(program, pen), [
      'type ${0x140}',
      'capability 2',
      'capability 1',
      'done',
    ]);
    expect(heard(program, eraser).first, 'type ${0x141}');
    expect(compositor.windows.single.takesPen, isTrue);
    expect(program.failed, isFalse);
  });

  test('a program that doesn\'t gets a finger', () {
    open(pens: false);
    expect(compositor.windows.single.takesPen, isFalse);
  });

  test('a pen comes near, presses, and stays with what it pressed', () {
    final program = open();
    final [pen, eraser] = tools(program);
    final window = compositor.windows.single;
    program.events.clear();
    window.penMove(const LinuxPen(10, 20, tilt: (x: 30, y: -15)));
    expect(heard(program, pen), [
      'proximity_in',
      'motion 10.0 20.0',
      'tilt 30.0 -15.0',
      'pressure 0',
      'frame',
    ]);

    program.events.clear();
    window
      ..penDown(3, const LinuxPen(11, 20, pressure: .5))
      ..penMove(const LinuxPen(90, 20, pressure: 1, lowerButton: true))
      ..penUp(const LinuxPen(90, 20));
    expect(heard(program, pen), [
      'motion 11.0 20.0',
      'tilt 0.0 0.0',
      'pressure 32768',
      'down',
      'frame',
      // Outside the window, still its stroke.
      'motion 90.0 20.0',
      'tilt 0.0 0.0',
      'pressure 65535',
      'button ${0x14b} 1',
      'frame',
      'motion 90.0 20.0',
      'tilt 0.0 0.0',
      'pressure 0',
      'up',
      'button ${0x14b} 0',
      'frame',
    ]);

    program.events.clear();
    window.penMove(const LinuxPen(90, 20));
    expect(heard(program, pen), ['proximity_out', 'frame']);

    program.events.clear();
    window.penDown(4, const LinuxPen(5, 5, pressure: 1, eraser: true));
    expect(heard(program, pen), isEmpty);
    expect(heard(program, eraser).first, 'proximity_in');
    window.penCancel();
    expect(heard(program, eraser).sublist(6), ['up', 'proximity_out', 'frame']);
    expect(program.count(10, 0), 0, reason: 'the pointer stays where it is');
    expect(program.failed, isFalse);
  });

  test('a window that closes lets go of the pen', () {
    final program = open();
    final [pen, _] = tools(program);
    final window = compositor.windows.single
      ..penDown(3, const LinuxPen(5, 5, pressure: 1));
    program.events.clear();
    program.request(8, XdgToplevel.iface, 0, []);
    expect(heard(program, pen), ['up', 'proximity_out', 'frame']);
    window
      ..penMove(const LinuxPen(6, 6, pressure: 1))
      ..penUp(const LinuxPen(6, 6));
    expect(heard(program, pen), hasLength(3));
    expect(program.failed, isFalse);
  });

  test('Android\'s lean and direction are a tilt to each side', () {
    void expectTilt(double direction, double x, double y) {
      final tilt = LinuxPen.tiltOf(math.pi / 6, direction);
      expect(tilt.x, closeTo(x, .01));
      expect(tilt.y, closeTo(y, .01));
    }

    expectTilt(0, 0, 30); // points away, so its top is near the person
    expectTilt(math.pi / 2, -30, 0); // points to the right
    expectTilt(-math.pi / 2, 30, 0);
    final upright = LinuxPen.tiltOf(0, 1);
    expect((upright.x, upright.y), (0, 0));
  });

  testWidgets('the person\'s pen draws in the window, and is gone when it is '
      'quiet', (t) async {
    late Program program;
    await t.runAsync(() async => program = open());
    final [pen, _] = tools(program);
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 64,
            height: 64,
            child: LinuxWindowView(window: compositor.windows.single),
          ),
        ),
      ),
    );
    program.events.clear();
    Future<void> send(PointerEvent event) => t.sendEventToBinding(event);
    const stylus = PointerDeviceKind.stylus;
    await send(const PointerHoverEvent(kind: stylus, position: Offset(8, 8)));
    await send(
      const PointerDownEvent(
        pointer: 7,
        kind: stylus,
        position: Offset(10, 12),
        pressure: .25,
        pressureMin: 0,
        buttons: kStylusContact,
      ),
    );
    await send(
      const PointerMoveEvent(
        pointer: 7,
        kind: stylus,
        position: Offset(20, 12),
        pressure: .75,
        pressureMin: 0,
        buttons: kStylusContact,
      ),
    );
    await send(
      const PointerUpEvent(pointer: 7, kind: stylus, position: Offset(20, 12)),
    );
    expect(
      heard(program, pen).where((e) => !e.startsWith('tilt') && e != 'frame'),
      [
        'proximity_in',
        'motion 8.0 8.0',
        'pressure 0',
        'motion 10.0 12.0',
        'pressure 16384',
        'down',
        'motion 20.0 12.0',
        'pressure 49151',
        'motion 20.0 12.0',
        'pressure 0',
        'up',
      ],
    );
    program.events.clear();
    await t.pump(const Duration(seconds: 2));
    expect(heard(program, pen), ['proximity_out', 'frame']);
  });
}
