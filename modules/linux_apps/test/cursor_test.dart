import 'dart:io';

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
  late Program program;
  late LinuxWindow window;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_cursor');
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    program = Program(server);
    openToplevel(program, 'Pointing');
    drawPicture(
      program,
      File('${dir.path}/pool'),
      surface: 6,
      pool: 9,
      buffer: 10,
    );
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 0, [41])
      ..bind('wp_cursor_shape_manager_v1', 2, 50)
      ..request(50, WpCursorShapeManagerV1.iface, 1, [51, 41]);
    window = compositor.windows.single;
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

  test('the shape a program picks shows over its window', () {
    program.request(51, WpCursorShapeDeviceV1.iface, 1, [
      0,
      WpCursorShapeDeviceV1Shape.text,
    ]);
    expect(
      window.cursor,
      WpCursorShapeDeviceV1Shape.defaultValue,
      reason: 'not while the pointer is elsewhere',
    );

    window.pointerMove(10, 10);
    program.request(51, WpCursorShapeDeviceV1.iface, 1, [
      0,
      WpCursorShapeDeviceV1Shape.text,
    ]);
    expect(window.cursor, WpCursorShapeDeviceV1Shape.text);

    // No surface for the pointer hides it.
    program.request(41, WlPointer.iface, 0, [0, null, 0, 0]);
    expect(window.cursor, LinuxWindow.noCursor);
    expect(program.failed, isFalse);
  });

  test('a shape that doesn\'t exist is refused', () {
    window.pointerMove(10, 10);
    program.request(51, WpCursorShapeDeviceV1.iface, 1, [0, 99]);
    expect(program.failed, isTrue);
  });

  testWidgets('the window shows the cursor the program picked', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    MouseCursor shown() => t
        .widget<MouseRegion>(
          find.descendant(
            of: find.byType(LinuxWindowView),
            matching: find.byType(MouseRegion),
          ),
        )
        .cursor;
    expect(shown(), SystemMouseCursors.basic);
    window.cursor = WpCursorShapeDeviceV1Shape.nwseResize;
    await t.pump();
    expect(shown(), SystemMouseCursors.resizeUpLeftDownRight);
    window.cursor = LinuxWindow.noCursor;
    await t.pump();
    expect(shown(), SystemMouseCursors.none);
  });

  /// Draws a 16 × 16 pointer picture on a new surface, 60.
  void drawCursor() {
    program.request(3, WlCompositor.iface, 0, [60]);
    drawPicture(
      program,
      File('${dir.path}/cursor'),
      surface: 60,
      pool: 61,
      buffer: 62,
      width: 16,
      height: 16,
    );
  }

  test('a pointer picture the program draws shows, with its tip where it '
      'says, and the arrow comes back when it goes', () {
    drawCursor();
    window.pointerMove(10, 10);
    program.request(41, WlPointer.iface, 0, [0, 60, 3, 4]);
    expect(window.cursor, LinuxWindow.pictureCursor);
    expect(window.cursorPicture?.surface.size, (width: 16.0, height: 16.0));
    expect((window.cursorPicture!.x, window.cursorPicture!.y), (3, 4));

    // Moving the picture keeps the tip on the same point of its content.
    program
      ..request(60, WlSurface.iface, 1, [62, -2, -1])
      ..request(60, WlSurface.iface, 6, []);
    expect((window.cursorPicture!.x, window.cursorPicture!.y), (5, 5));

    program.request(51, WpCursorShapeDeviceV1.iface, 1, [
      0,
      WpCursorShapeDeviceV1Shape.text,
    ]);
    expect(window.cursorPicture, isNull);
    program.request(41, WlPointer.iface, 0, [0, 60, 3, 4]);
    expect(window.cursor, LinuxWindow.pictureCursor);

    program.request(60, WlSurface.iface, 0, []);
    expect(window.cursor, WpCursorShapeDeviceV1Shape.defaultValue);
    expect(window.cursorPicture, isNull);
    expect(program.failed, isFalse);
  });

  test('a window\'s own surface can\'t be the pointer\'s picture', () {
    window.pointerMove(10, 10);
    program.request(41, WlPointer.iface, 0, [0, 6, 0, 0]);
    expect(program.failed, isTrue);
  });

  testWidgets('the window draws the program\'s pointer picture under the '
      'mouse, and hides the system\'s', (t) async {
    drawCursor();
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
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(30, 20));
    await mouse.moveTo(const Offset(30, 20));
    program.request(41, WlPointer.iface, 0, [0, 60, 3, 4]);
    await t.pump();

    final picture = find.byWidgetPredicate(
      (w) =>
          w is LinuxSurfaceView && w.surface == window.cursorPicture?.surface,
    );
    expect(picture, findsOneWidget);
    expect(t.getTopLeft(picture), const Offset(27, 16));
    expect(t.getSize(picture), const Size(16, 16));
    expect(
      t
          .widget<MouseRegion>(
            find.descendant(
              of: find.byType(LinuxWindowView),
              matching: find.byType(MouseRegion),
            ),
          )
          .cursor,
      SystemMouseCursors.none,
    );

    await mouse.moveTo(const Offset(40, 30));
    await t.pump();
    expect(t.getTopLeft(picture), const Offset(37, 26));
  });

  test('every shape has a cursor of its own', () {
    final cursors = {
      for (
        var shape = WpCursorShapeDeviceV1Shape.defaultValue;
        shape <= WpCursorShapeDeviceV1Shape.allResize;
        shape++
      )
        linuxCursor(shape),
    };
    // allResize shares move's, and dndAsk contextMenu's.
    expect(cursors, hasLength(WpCursorShapeDeviceV1Shape.allResize - 2));
  });
}
