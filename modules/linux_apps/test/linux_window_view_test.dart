import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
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
  });
}
