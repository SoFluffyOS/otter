import 'dart:io';
import 'dart:typed_data';

import 'package:wayland_server/wayland_server.dart';

/// A program in memory: it sends requests by signature and keeps the
/// events it gets back.
class Program implements Transport {
  Program(WaylandServer server) {
    server.addClient(this);
  }

  late void Function(Uint8List bytes, List<Fd> fds) _deliver;
  final _framer = MessageFramer();
  final events = <RawMessage>[];

  /// The descriptors the program was sent.
  final received = <Fd>[];

  /// Every descriptor ever sent. A test that takes one as a file closes it
  /// there; its socket, once garbage, would close the number again, which
  /// another test's file may have by then.
  static final _kept = <Fd>[];

  @override
  void start(
    void Function(Uint8List bytes, List<Fd> fds) onData,
    void Function() onClosed,
  ) => _deliver = onData;

  @override
  void send(Uint8List bytes, List<Fd> fds) {
    events.addAll(_framer.add(bytes));
    received.addAll(fds);
    _kept.addAll(fds);
  }

  @override
  void close() {}

  void request(int id, Interface interface, int opcode, List<Object?> args) {
    final fds = <Fd>[];
    _deliver(
      encodeMessage(id, opcode, interface.requests[opcode].args, args, fds),
      fds,
    );
  }

  /// Binds the global named [interface] as [id], through [registry].
  void bind(String interface, int version, int id, {int registry = 2}) {
    final name = globals[interface]!;
    _deliver(
      encodeMessage(
        registry,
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

/// Opens a toplevel titled [title] as a program does: binds the globals,
/// makes surface 6, xdg_surface 7 and toplevel 8, and commits once.
void openToplevel(Program program, String title) {
  program
    ..request(1, WlDisplay.iface, 1, [2])
    ..bind('wl_compositor', 6, 3)
    ..bind('wl_shm', 1, 4)
    ..bind('xdg_wm_base', 6, 5)
    ..request(3, WlCompositor.iface, 0, [6])
    ..request(5, XdgWmBase.iface, 2, [7, 6])
    ..request(7, XdgSurface.iface, 1, [8])
    ..request(8, XdgToplevel.iface, 2, [title])
    ..request(6, WlSurface.iface, 6, []);
}

/// Commits a [width] × [height] picture to [surface] from a new pool
/// [pool] and buffer [buffer] over [file], as a program does. wl_shm must
/// be bound as 4. A texture reads the pool by its descriptor's [number].
void drawPicture(
  Program program,
  File file, {
  required int surface,
  required int pool,
  required int buffer,
  int width = 64,
  int height = 64,
  int format = WlShmFormat.argb8888,
  int? number,
}) {
  final size = width * height * 4;
  if (!file.existsSync() || file.lengthSync() < size) {
    file.writeAsBytesSync(Uint8List(size));
  }
  program
    ..request(4, WlShm.iface, 0, [
      pool,
      Fd(file.openSync(), number: number),
      size,
    ])
    ..request(pool, WlShmPool.iface, 0, [
      buffer,
      0,
      width,
      height,
      width * 4,
      format,
    ])
    ..request(surface, WlSurface.iface, 1, [buffer, 0, 0])
    ..request(surface, WlSurface.iface, 6, []);
}
