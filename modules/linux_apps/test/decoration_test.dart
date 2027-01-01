import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/kde_decoration.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program program;

  setUp(() {
    server = WaylandServer(interfaces: linuxInterfaces);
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

  group('GTK, which says it in KDE\'s way,', () {
    const manager = KdeDecorationManager.iface;
    const decoration = KdeDecoration.iface;

    setUp(() => program.bind('org_kde_kwin_server_decoration_manager', 1, 40));

    List<Object?> last(int id, Interface interface) => decodeArgs(
      interface.events[0].args,
      program.events.lastWhere((e) => e.objectId == id).body,
      [],
    );

    test('is told that Otter draws title bars', () {
      expect(last(40, manager), [KdeDecorationMode.server]);
    });

    test('gets Otter\'s title bar for a plain window, and none for one with '
        'a header bar', () {
      final window = compositor.windows.single;
      expect(window.drawsFrame, isTrue, reason: 'it has said nothing yet');
      var changes = 0;
      window.addListener(() => changes += 1);
      program
        ..request(40, manager, 0, [41, 6])
        ..request(41, decoration, 1, [KdeDecorationMode.server]);
      expect(window.drawsFrame, isFalse);
      expect(window.frameless, isFalse);
      expect(changes, 1);
      expect(last(41, decoration), [KdeDecorationMode.server]);

      program.request(41, decoration, 1, [KdeDecorationMode.client]);
      expect(window.frameless, isTrue);
      expect(last(41, decoration), [KdeDecorationMode.client]);
      // Saying it again changes nothing.
      program.request(41, decoration, 1, [KdeDecorationMode.client]);
      expect(changes, 2);
      program.request(41, decoration, 0, []);
      expect(window.frameless, isTrue);
      expect(program.failed, isFalse);
    });
  });
}
