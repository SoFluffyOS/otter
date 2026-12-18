import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

/// A program in memory: it sends requests by signature and keeps the
/// events it gets back.
class _Program implements Transport {
  _Program(WaylandServer server) {
    server.addClient(this);
  }

  late void Function(Uint8List bytes, List<Fd> fds) _deliver;
  final _framer = MessageFramer();
  final events = <RawMessage>[];

  @override
  void start(
    void Function(Uint8List bytes, List<Fd> fds) onData,
    void Function() onClosed,
  ) => _deliver = onData;

  @override
  void send(Uint8List bytes, List<Fd> fds) => events.addAll(_framer.add(bytes));

  @override
  void close() {}

  void request(int id, Interface interface, int opcode, List<Object?> args) {
    final fds = <Fd>[];
    _deliver(
      encodeMessage(id, opcode, interface.requests[opcode].args, args, fds),
      fds,
    );
  }

  /// Binds the global named [interface] as [id], through registry 2.
  void bind(String interface, int version, int id) {
    final name = globals[interface]!;
    _deliver(
      encodeMessage(
        2,
        0,
        const [
          Arg('name', ArgType.uint),
          Arg('interface', ArgType.string),
          Arg('version', ArgType.uint),
          Arg('id', ArgType.newId, interface: 'x'),
        ],
        [name, interface, version, id],
        [],
      ),
      [],
    );
  }

  Map<String, int> get globals => {
    for (final event in events)
      if (event.objectId == 2 && event.opcode == 0)
        if (decodeArgs(WlRegistry.iface.events[0].args, event.body, []) case [
          final int name,
          final String interface,
          _,
        ])
          interface: name,
  };

  int count(int id, int opcode) => events
      .where((event) => event.objectId == id && event.opcode == opcode)
      .length;

  bool get failed => count(1, 0) > 0;
}

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late List<String> log;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_wayland');
    server = WaylandServer();
    log = [];
    compositor = LinuxCompositor(server, log: log.add);
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    dir.deleteSync(recursive: true);
  });

  test('a toplevel becomes a window with its title, then its picture', () {
    // A 2 × 2 picture in a pool of 16 bytes.
    final pool = File('${dir.path}/pool')
      ..writeAsBytesSync(List.generate(16, (i) => i + 1));
    final program = _Program(server)..request(1, WlDisplay.iface, 1, [2]);
    expect(
      program.globals.keys,
      containsAll(['wl_compositor', 'wl_shm', 'xdg_wm_base', 'wl_output']),
    );
    program
      ..bind('wl_compositor', 6, 3)
      ..bind('wl_shm', 1, 4)
      ..bind('xdg_wm_base', 6, 5)
      // wl_compositor.create_surface, xdg_wm_base.get_xdg_surface,
      // xdg_surface.get_toplevel, set_title, set_app_id.
      ..request(3, WlCompositor.iface, 0, [6])
      ..request(5, XdgWmBase.iface, 2, [7, 6])
      ..request(7, XdgSurface.iface, 1, [8])
      ..request(8, XdgToplevel.iface, 2, ['Hello'])
      ..request(8, XdgToplevel.iface, 3, ['org.example.Hello'])
      // The first commit, without a buffer, asks for a configure.
      ..request(6, WlSurface.iface, 6, []);
    expect(program.failed, isFalse);
    final window = compositor.windows.single;
    expect((window.title, window.appId), ('Hello', 'org.example.Hello'));
    expect(program.count(8, 0), 1, reason: 'xdg_toplevel.configure');
    expect(program.count(7, 0), 1, reason: 'xdg_surface.configure');
    expect(window.frame, isNull);

    program
      ..request(4, WlShm.iface, 0, [9, Fd(pool.openSync()), 16])
      ..request(9, WlShmPool.iface, 0, [10, 0, 2, 2, 8, WlShmFormat.argb8888])
      ..request(6, WlSurface.iface, 1, [10, 0, 0])
      ..request(6, WlSurface.iface, 3, [11])
      ..request(6, WlSurface.iface, 6, []);
    expect(program.failed, isFalse);
    expect(window.frames, 1);
    expect(window.frame!.width, 2);
    expect(window.frame!.pixels, List.generate(16, (i) => i + 1));
    expect(program.count(10, 0), 1, reason: 'the buffer is released');
    expect(program.count(11, 0), 1, reason: 'the frame callback is done');
    expect(log, containsAll(['window opened', 'first picture, 2x2']));

    // xdg_toplevel.destroy closes the window.
    program.request(8, XdgToplevel.iface, 0, []);
    expect(compositor.windows, isEmpty);
  });

  test('the output tells programs its size and name', () {
    final program = _Program(server)
      ..request(1, WlDisplay.iface, 1, [2])
      ..bind('wl_output', 4, 3);
    expect(program.count(3, 0), 1, reason: 'geometry');
    expect(program.count(3, 1), 1, reason: 'mode');
    expect(program.count(3, 4), 1, reason: 'name');
    expect(program.count(3, 2), 1, reason: 'done');
  });
}
