import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  testWidgets('a window that keeps its size sits in the middle', (t) async {
    final dir = Directory.systemTemp.createTempSync('otter_view');
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    addTearDown(() {
      server.close();
      compositor.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    final program = Program(server);
    openToplevel(program, 'Dialog');
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41])
      // A 200 × 100 dialog that can't be resized: min and max size.
      ..request(8, XdgToplevel.iface, 7, [200, 100])
      ..request(8, XdgToplevel.iface, 8, [200, 100]);
    await t.runAsync(() async {
      drawPicture(
        program,
        File('${dir.path}/pool'),
        surface: 6,
        pool: 30,
        buffer: 31,
        width: 200,
        height: 100,
      );
    });
    final window = compositor.windows.single;

    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: LinuxWindowView(window: window),
          ),
        ),
      ),
    );
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: t.getCenter(find.byType(LinuxWindowView)));
    await mouse.moveBy(const Offset(1, 1));
    await t.pump();

    final enter = program.events.firstWhere(
      (e) => e.objectId == 41 && e.opcode == 0,
    );
    final [_, surface, x, y] = decodeArgs(
      WlPointer.iface.events[0].args,
      enter.body,
      [],
    );
    expect(surface, 6);
    expect((x, y), (101.0, 51.0), reason: 'the middle, plus the move');

    // The buttons at a mouse's side are a program's own, as for a page back.
    program.events.clear();
    for (final button in [kBackMouseButton, kForwardMouseButton]) {
      final side = TestPointer(9, PointerDeviceKind.mouse, null, button);
      await t.sendEventToBinding(
        side.down(t.getCenter(find.byType(LinuxWindowView))),
      );
      await t.sendEventToBinding(side.up());
    }
    expect(
      [
        for (final event in program.events)
          if (event.objectId == 41 && event.opcode == 3)
            decodeArgs(
              WlPointer.iface.events[3].args,
              event.body,
              [],
            ).sublist(2),
      ],
      [
        [linuxSideButton, 1],
        [linuxSideButton, 0],
        [linuxExtraButton, 1],
        [linuxExtraButton, 0],
      ],
    );
  });

  testWidgets('a program that keeps a size too large shows whole, smaller', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('otter_view');
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    addTearDown(() {
      server.close();
      compositor.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    final program = Program(server);
    openToplevel(program, 'Benchmark');
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41]);
    final window = compositor.windows.single;
    var pool = 30;
    Future<void> draw(int width, int height) async {
      await t.runAsync(() async {
        drawPicture(
          program,
          File('${dir.path}/pool$pool'),
          surface: 6,
          pool: pool,
          buffer: pool + 1,
          width: width,
          height: height,
        );
      });
      pool += 2;
      await t.pump();
    }

    // Answers the newest size Otter asked for.
    void answer() {
      final event = program.events.lastWhere(
        (e) => e.objectId == 7 && e.opcode == 0,
      );
      final args = decodeArgs(XdgSurface.iface.events[0].args, event.body, []);
      program.request(7, XdgSurface.iface, 4, args);
    }

    Rect shown() {
      final box = t.renderObject<RenderBox>(find.byType(LinuxSurfaceView));
      final view = t.getTopLeft(find.byType(LinuxWindowView));
      return MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ).shift(-view);
    }

    answer();
    await draw(800, 300);
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: LinuxWindowView(window: window),
          ),
        ),
      ),
    );
    window.resize(400, 300);
    await draw(800, 300);
    expect(window.keptSize, isNull, reason: 'it may not know the size yet');
    expect(shown(), const Rect.fromLTWH(0, 0, 800, 300));

    answer();
    await draw(800, 300);
    expect(window.keptSize, (width: 800.0, height: 300.0));
    expect(shown(), const Rect.fromLTWH(0, 75, 400, 150));

    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    final corner = t.getTopLeft(find.byType(LinuxWindowView));
    await mouse.addPointer(location: corner + const Offset(100, 100));
    await mouse.moveTo(corner + const Offset(200, 125));
    await t.pump();
    final enter = program.events.firstWhere(
      (e) => e.objectId == 41 && e.opcode == 0,
    );
    final at = decodeArgs(WlPointer.iface.events[0].args, enter.body, []);
    expect(at.sublist(2), [400.0, 100.0], reason: 'in the program\'s points');

    // One that starts to follow is shown as it is again.
    await draw(400, 300);
    expect(window.keptSize, isNull);
    expect(shown(), const Rect.fromLTWH(0, 0, 400, 300));

    // One that can't be so narrow is asked for the window's shape, which
    // fills it.
    List<Object?> asked() => decodeArgs(
      XdgToplevel.iface.events[0].args,
      program.events.lastWhere((e) => e.objectId == 8 && e.opcode == 0).body,
      [],
    ).sublist(0, 2);
    expect(asked(), [400, 300]);
    program.request(8, XdgToplevel.iface, 8, [800, 200]);
    expect(asked(), [800, 600]);
    answer();
    await draw(800, 600);
    expect(window.keptSize, (width: 800.0, height: 600.0));
    expect(shown(), const Rect.fromLTWH(0, 0, 400, 300));
    program.request(8, XdgToplevel.iface, 8, [300, 200]);
    expect(asked(), [400, 300]);
    expect(program.failed, isFalse);
  });

  test('a window that is the whole picture stays so when only the picture '
      'changes, as Qt 5 leaves it at times', () {
    final dir = Directory.systemTemp.createTempSync('otter_view_bounds');
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    addTearDown(() {
      server.close();
      compositor.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    final program = Program(server);
    openToplevel(program, 'Wizard');
    final window = compositor.windows.single;
    var pool = 30;
    void draw(int width, int height) {
      drawPicture(
        program,
        File('${dir.path}/pool$pool'),
        surface: 6,
        pool: pool,
        buffer: pool + 1,
        width: width,
        height: height,
      );
      pool += 2;
    }

    void bounds(int x, int y, int width, int height) =>
        program.request(7, XdgSurface.iface, 3, [x, y, width, height]);

    bounds(0, 0, 80, 45);
    draw(80, 45);
    draw(230, 45);
    expect(window.geometry, (x: 0, y: 0, width: 230, height: 45));
    bounds(0, 0, 80, 45);
    draw(80, 45);
    expect(window.geometry, (x: 0, y: 0, width: 80, height: 45));

    // One with a shadow around it is where the program says.
    bounds(10, 10, 80, 45);
    draw(100, 65);
    draw(120, 65);
    expect(window.geometry, (x: 10, y: 10, width: 80, height: 45));
    expect(program.failed, isFalse);
  });

  testWidgets('a finger is a touch for a program that takes them, and the '
      'left button for one that doesn\'t', (t) async {
    final dir = Directory.systemTemp.createTempSync('otter_view_touch');
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    addTearDown(() {
      server.close();
      compositor.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    final program = Program(server);
    openToplevel(program, 'Touching');
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41]);
    await t.runAsync(() async {
      drawPicture(
        program,
        File('${dir.path}/pool'),
        surface: 6,
        pool: 30,
        buffer: 31,
      );
    });
    final window = compositor.windows.single;
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 64,
            height: 64,
            child: LinuxWindowView(window: window),
          ),
        ),
      ),
    );

    await t.tapAt(const Offset(10, 10));
    expect(program.count(41, 3), 2, reason: 'press and release');

    program.request(40, WlSeat.iface, 2, [42]);
    await t.dragFrom(const Offset(20, 20), const Offset(0, 30));
    await t.pump();
    expect(program.count(42, 0), 1, reason: 'down');
    expect(program.count(42, 2), greaterThan(0), reason: 'motion');
    expect(program.count(42, 1), 1, reason: 'up');
    expect(program.count(41, 3), 2, reason: 'no more buttons');
    expect(program.failed, isFalse);
  });

  testWidgets('nothing shows through a picture whose fourth bytes mean '
      'nothing, and through one whose do', (t) async {
    final dir = Directory.systemTemp.createTempSync('otter_view_solid');
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    addTearDown(() {
      server.close();
      compositor.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a pool open until the server lets it go.
      }
    });
    final program = Program(server);
    openToplevel(program, 'Solid');
    final surface = compositor.windows.single.surface;
    final edge = GlobalKey();

    Future<List<int>> drawn(int format, int ids) async {
      await t.runAsync(() async {
        drawPicture(
          program,
          // Black, and 0 in every fourth byte.
          File('${dir.path}/pool$ids'),
          surface: 6,
          pool: ids,
          buffer: ids + 1,
          format: format,
        );
      });
      await t.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: edge,
            child: ColoredBox(
              color: const Color(0xffff8000),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: LinuxSurfaceView(surface: surface),
              ),
            ),
          ),
        ),
      );
      // The picture becomes an image outside of the test's time.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump();
      final boundary =
          edge.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = boundary.toImageSync();
      addTearDown(image.dispose);
      final bytes = await t.runAsync(image.toByteData);
      return bytes!.buffer.asUint8List(0, 4);
    }

    expect(await drawn(WlShmFormat.xrgb8888, 30), [0, 0, 0, 255]);
    expect(await drawn(WlShmFormat.argb8888, 40), [255, 128, 0, 255]);
  });
}
