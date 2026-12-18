import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program program;
  late LinuxWindow window;

  File pool(String name) => File('${dir.path}/$name');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_subsurface');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    program = Program(server);
    openToplevel(program, 'Layers');
    // The toplevel shows 64 × 64; surface 21 sits on it as subsurface 22,
    // through wl_subcompositor 20.
    drawPicture(program, pool('top'), surface: 6, pool: 30, buffer: 31);
    program
      ..bind('wl_subcompositor', 1, 20)
      ..request(3, WlCompositor.iface, 0, [21])
      ..request(20, WlSubcompositor.iface, 1, [22, 21, 6]);
    window = compositor.windows.single;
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

  test('a synchronized subsurface shows with its parent\'s commit', () {
    drawPicture(program, pool('sub'), surface: 21, pool: 32, buffer: 33);
    program.request(22, WlSubsurface.iface, 1, [10, 20]);
    final sub = window.surface.above.single;
    expect(sub.frame, isNull, reason: 'waits for the parent');
    program.request(6, WlSurface.iface, 6, []);
    expect(program.failed, isFalse);
    expect(sub.frame!.width, 64);
    expect((sub.x, sub.y), (10, 20));
  });

  test('a desynchronized subsurface shows at once', () {
    program.request(22, WlSubsurface.iface, 5, []);
    drawPicture(program, pool('sub'), surface: 21, pool: 32, buffer: 33);
    expect(window.surface.above.single.frame, isNotNull);
  });

  test('a subsurface placed below its parent is drawn under it', () {
    program
      ..request(22, WlSubsurface.iface, 3, [6])
      ..request(6, WlSurface.iface, 6, []);
    expect(window.surface.above, isEmpty);
    expect(window.surface.below, hasLength(1));
  });

  test('the pointer lands on a subsurface, unless its input region is '
      'empty', () {
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41])
      ..request(22, WlSubsurface.iface, 5, []);
    drawPicture(program, pool('sub'), surface: 21, pool: 32, buffer: 33);
    window.pointerMove(5, 5);
    final enters = [
      for (final event in program.events)
        if (event.objectId == 41 && event.opcode == 0)
          decodeArgs(WlPointer.iface.events[0].args, event.body, [])[1],
    ];
    expect(enters, [21], reason: 'the subsurface covers the toplevel');

    // An empty input region, as an EGL subsurface over a toolkit's window
    // has: the pointer goes to the toplevel under it.
    program
      ..request(3, WlCompositor.iface, 1, [42])
      ..request(21, WlSurface.iface, 5, [42])
      ..request(21, WlSurface.iface, 6, []);
    window.pointerMove(6, 6);
    final last = program.events.lastWhere(
      (event) => event.objectId == 41 && event.opcode == 0,
    );
    expect(decodeArgs(WlPointer.iface.events[0].args, last.body, [])[1], 6);
    expect(program.failed, isFalse);
  });

  test('a destroyed subsurface leaves its parent', () {
    program.request(22, WlSubsurface.iface, 0, []);
    expect(window.surface.above, isEmpty);
    expect(program.failed, isFalse);
  });

  test('a surface cannot sit on itself', () {
    program
      ..request(3, WlCompositor.iface, 0, [23])
      ..request(20, WlSubcompositor.iface, 1, [24, 6, 21]);
    expect(program.failed, isTrue);
  });
}
