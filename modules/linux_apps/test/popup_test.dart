import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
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
    dir = Directory.systemTemp.createTempSync('otter_popup');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    program = Program(server);
    openToplevel(program, 'Menus');
    drawPicture(
      program,
      pool('top'),
      surface: 6,
      pool: 30,
      buffer: 31,
      width: 200,
      height: 100,
    );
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

  /// Opens a 50 × 30 menu (surface 21, xdg_surface 22, popup 23) below
  /// the button at [button], through positioner 20.
  void openMenu(
    ({int x, int y, int width, int height}) button, {
    int adjust = 0,
  }) {
    program
      ..request(5, XdgWmBase.iface, 1, [20])
      ..request(20, XdgPositioner.iface, 1, [50, 30])
      ..request(20, XdgPositioner.iface, 2, [
        button.x,
        button.y,
        button.width,
        button.height,
      ])
      ..request(20, XdgPositioner.iface, 3, [6])
      ..request(20, XdgPositioner.iface, 4, [8])
      ..request(20, XdgPositioner.iface, 5, [adjust])
      ..request(3, WlCompositor.iface, 0, [21])
      ..request(5, XdgWmBase.iface, 2, [22, 21])
      ..request(22, XdgSurface.iface, 2, [23, 7, 20])
      ..request(21, WlSurface.iface, 6, []);
  }

  List<Object?> configure() => decodeArgs(
    XdgPopup.iface.events[0].args,
    program.events.lastWhere((e) => e.objectId == 23 && e.opcode == 0).body,
    [],
  );

  test('a menu opens below its button, over the window', () {
    openMenu((x: 10, y: 10, width: 20, height: 20));
    expect(program.failed, isFalse);
    expect(configure(), [10, 30, 50, 30]);
    drawPicture(
      program,
      pool('menu'),
      surface: 21,
      pool: 32,
      buffer: 33,
      width: 50,
      height: 30,
    );
    final popup = window.popups.single;
    expect((popup.x, popup.y), (10.0, 30.0));
  });

  test('a menu near the edge slides back inside the window', () {
    openMenu((x: 180, y: 10, width: 10, height: 10), adjust: 1);
    expect(configure().first, 150);
  });

  test('the pointer reaches the menu, and a click outside closes it', () {
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41]);
    openMenu((x: 10, y: 10, width: 20, height: 20));
    drawPicture(
      program,
      pool('menu'),
      surface: 21,
      pool: 32,
      buffer: 33,
      width: 50,
      height: 30,
    );
    program.request(23, XdgPopup.iface, 1, [40, 0]);

    window.pointerMove(15, 35);
    final enter = program.events.lastWhere(
      (e) => e.objectId == 41 && e.opcode == 0,
    );
    expect(decodeArgs(WlPointer.iface.events[0].args, enter.body, [])[1], 21);

    window
      ..pointerMove(150, 80)
      ..pointerButton(linuxLeftButton, pressed: true)
      ..pointerButton(linuxLeftButton, pressed: false);
    expect(program.count(23, 1), 1, reason: 'popup_done');
    expect(program.count(41, 3), 0, reason: 'the click went nowhere');

    program.request(23, XdgPopup.iface, 0, []);
    expect(window.popups, isEmpty);
    expect(program.failed, isFalse);
  });

  test('a popup without a size is refused', () {
    program
      ..request(5, XdgWmBase.iface, 1, [20])
      ..request(3, WlCompositor.iface, 0, [21])
      ..request(5, XdgWmBase.iface, 2, [22, 21])
      ..request(22, XdgSurface.iface, 2, [23, 7, 20]);
    expect(program.failed, isTrue);
  });
}
