import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program program;
  late File pool;
  const width = 8, height = 32, row = width * 4, size = row * height;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_damage');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    program = Program(server);
    openToplevel(program, 'Damage');
    pool = File('${dir.path}/pool')
      ..writeAsBytesSync(Uint8List(size)..fillRange(0, size, 1));
    drawPicture(
      program,
      pool,
      surface: 6,
      pool: 30,
      buffer: 31,
      width: width,
      height: height,
    );
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps the pool open until the server lets it go.
    }
  });

  /// Fills the pool with [value] and commits it as a new buffer, after
  /// [damage] requests on surface 6.
  void redraw(int value, int buffer, void Function() damage) {
    final file = File('${dir.path}/pool$buffer')
      ..writeAsBytesSync(Uint8List(size)..fillRange(0, size, value));
    program
      ..request(4, WlShm.iface, 0, [buffer + 100, Fd(file.openSync()), size])
      ..request(buffer + 100, WlShmPool.iface, 0, [
        buffer,
        0,
        width,
        height,
        row,
        WlShmFormat.argb8888,
      ])
      ..request(6, WlSurface.iface, 1, [buffer, 0, 0]);
    damage();
    program.request(6, WlSurface.iface, 6, []);
  }

  /// The value of the picture's first byte in each row.
  List<int> rows() {
    final pixels = compositor.windows.single.frame!.pixels;
    return [for (var y = 0; y < height; y++) pixels[y * row]];
  }

  test('only the rows a program damaged are read; the rest stay', () {
    redraw(2, 40, () {
      program
        ..request(6, WlSurface.iface, 9, [0, 4, width, 2])
        ..request(6, WlSurface.iface, 9, [2, 10, 1, 2]);
    });
    expect(rows(), [
      for (var y = 0; y < height; y++) y >= 4 && y < 12 ? 2 : 1,
    ], reason: 'rows 4 to 11, the span of both');
    expect(program.failed, isFalse);
  });

  test('damage in surface points, or none, reads the whole picture', () {
    redraw(3, 40, () {
      program.request(6, WlSurface.iface, 2, [0, 0, 1, 1]);
    });
    expect(rows(), everyElement(3));
    redraw(4, 41, () {});
    expect(rows(), everyElement(4));
  });

  test('damage over more than half the rows reads the whole picture', () {
    redraw(6, 40, () {
      program.request(6, WlSurface.iface, 9, [0, 0, width, height ~/ 2 + 1]);
    });
    expect(rows(), everyElement(6));
  });

  test('damage outside the picture reads nothing new', () {
    redraw(5, 40, () {
      program.request(6, WlSurface.iface, 9, [0, height + 5, width, 4]);
    });
    expect(rows(), everyElement(1));
  });

  test('opaque sets every alpha and keeps the colours', () {
    final pixels = Uint8List.fromList([1, 2, 3, 0, 4, 5, 6, 9]);
    expect(opaque(pixels), [1, 2, 3, 255, 4, 5, 6, 255]);
    expect(pixels[3], 0, reason: 'the original stays');
  });
}
