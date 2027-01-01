import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program program;

  setUp(() {
    server = WaylandServer();
    compositor = LinuxCompositor(server);
    program = Program(server);
    openToplevel(program, 'Framed');
    program.bind('zxdg_decoration_manager_v1', 1, 30);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
  });

  int indexOf(int id, int opcode, {int from = 0}) => program.events.indexWhere(
    (e) => e.objectId == id && e.opcode == opcode,
    from,
  );

  test('a program that asks is told Otter draws the frame, then gets a '
      'configure', () {
    final before = program.count(7, 0);
    program.request(30, ZxdgDecorationManagerV1.iface, 1, [31, 8]);
    final told = indexOf(31, 0);
    expect(told, isNot(-1));
    expect(
      decodeArgs(
        ZxdgToplevelDecorationV1.iface.events[0].args,
        program.events[told].body,
        [],
      ),
      [ZxdgToplevelDecorationV1Mode.serverSide],
    );
    expect(program.count(7, 0), before + 1);
    expect(indexOf(7, 0, from: told), isNot(-1), reason: 'configure follows');

    // One that would rather draw its own does.
    program.request(31, ZxdgToplevelDecorationV1.iface, 1, [
      ZxdgToplevelDecorationV1Mode.clientSide,
    ]);
    expect(program.count(31, 0), 2);
    expect(
      decodeArgs(
        ZxdgToplevelDecorationV1.iface.events[0].args,
        program.events.lastWhere((e) => e.objectId == 31).body,
        [],
      ),
      [ZxdgToplevelDecorationV1Mode.clientSide],
    );
    expect(program.failed, isFalse);
  });

  test('a second decoration for one window is refused', () {
    program
      ..request(30, ZxdgDecorationManagerV1.iface, 1, [31, 8])
      ..request(30, ZxdgDecorationManagerV1.iface, 1, [32, 8]);
    expect(program.failed, isTrue);
  });

  test('a mode that doesn\'t exist is refused', () {
    program
      ..request(30, ZxdgDecorationManagerV1.iface, 1, [31, 8])
      ..request(31, ZxdgToplevelDecorationV1.iface, 1, [7]);
    expect(program.failed, isTrue);
  });
}
