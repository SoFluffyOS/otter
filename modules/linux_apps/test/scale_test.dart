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

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_scale');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    program = Program(server);
    openToplevel(program, 'Sharp');
    program.bind('wl_output', 4, 20);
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

  List<Object?> last(int id, int opcode, Interface interface) => decodeArgs(
    interface.events[opcode].args,
    program.events
        .lastWhere((e) => e.objectId == id && e.opcode == opcode)
        .body,
    [],
  );

  test('programs are told the screen\'s scale, up to the most allowed', () {
    expect(last(20, 3, WlOutput.iface), [1]);
    compositor.pixelRatio = 2.625;
    expect(last(20, 3, WlOutput.iface), [2], reason: 'capped at 2');
    expect(compositor.pixelRatio, 2);
    compositor
      ..maxScale = 3
      ..pixelRatio = 2.625;
    expect(last(20, 3, WlOutput.iface), [3]);
  });

  test('programs are told the desktop\'s size as their screen\'s, in '
      'pixels at the scale they draw', () {
    List<Object?> mode() => last(20, 1, WlOutput.iface).sublist(1, 3);
    expect(mode(), [1280, 800]);
    compositor.screen = (width: 412, height: 780);
    expect(mode(), [412, 780]);
    expect(program.count(20, 2), 2, reason: 'done after each');
    compositor.pixelRatio = 2.625;
    expect(mode(), [824, 1560], reason: 'at scale 2');
    expect(last(20, 3, WlOutput.iface), [2]);
  });

  test('a picture drawn at scale 2 is half its pixels in points', () {
    program.request(6, WlSurface.iface, 8, [2]);
    drawPicture(
      program,
      File('${dir.path}/pool'),
      surface: 6,
      pool: 30,
      buffer: 31,
      width: 200,
      height: 100,
    );
    expect(window.surface.scale, 2);
    expect(window.surface.size, (width: 100.0, height: 50.0));
    expect(program.count(6, 0), 1, reason: 'the surface entered the output');
  });

  test('a viewport crops and stretches the picture', () {
    program
      ..bind('wp_viewporter', 1, 21)
      ..request(21, WpViewporter.iface, 1, [22, 6])
      ..request(22, WpViewport.iface, 1, [10.0, 10.0, 20.0, 20.0])
      ..request(22, WpViewport.iface, 2, [300, 200]);
    drawPicture(
      program,
      File('${dir.path}/pool'),
      surface: 6,
      pool: 30,
      buffer: 31,
    );
    expect(program.failed, isFalse);
    expect(window.surface.size, (width: 300.0, height: 200.0));
    expect(window.surface.crop, (x: 10.0, y: 10.0, width: 20.0, height: 20.0));
  });

  test('fractional scaling hears the exact ratio, in 120ths', () {
    program
      ..bind('wp_fractional_scale_manager_v1', 1, 23)
      ..request(23, WpFractionalScaleManagerV1.iface, 1, [24, 6]);
    expect(last(24, 0, WpFractionalScaleV1.iface), [120]);
    compositor.pixelRatio = 1.5;
    expect(last(24, 0, WpFractionalScaleV1.iface), [180]);
    program.request(23, WpFractionalScaleManagerV1.iface, 1, [25, 6]);
    expect(program.failed, isTrue, reason: 'one per surface');
  });
}
