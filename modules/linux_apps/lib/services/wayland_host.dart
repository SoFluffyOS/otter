import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:wayland_server/wayland_server.dart';

/// Otter's compositor on a Unix socket that Debian's programs connect to.
class WaylandHost {
  WaylandHost._(this.server, this.compositor, this._socket);

  /// The protocol side.
  final WaylandServer server;

  /// The windows and their pictures.
  final LinuxCompositor compositor;

  final WaylandSocket _socket;

  /// Where the socket is on this device.
  String get path => _socket.path;

  /// Opens the socket at [path], replacing one left by an earlier run.
  /// [keymap] is the XKB keymap file keyboards get, ending in a zero byte.
  /// Programs share [clipboard], the device's own unless told otherwise.
  /// [log] hears what programs do, for debugging.
  static Future<WaylandHost> start(
    String path, {
    File? keymap,
    SharedClipboard clipboard = const DeviceClipboard(),
    void Function(String message)? log,
  }) async {
    Directory(File(path).parent.path).createSync(recursive: true);
    final server = WaylandServer();
    final compositor = LinuxCompositor(
      server,
      keymap: keymap,
      clipboard: clipboard,
      textures: PictureTextures.platform,
      log: log,
    );
    final socket = await WaylandSocket.bind(server, path);
    log?.call('listening');
    return WaylandHost._(server, compositor, socket);
  }

  /// Closes the socket and disconnects every program.
  Future<void> close() async {
    await _socket.close();
    server.close();
    compositor.dispose();
  }
}

/// The device's clipboard, through Flutter.
class DeviceClipboard implements SharedClipboard {
  const DeviceClipboard();

  @override
  Future<String?> readText() async =>
      (await Clipboard.getData(Clipboard.kTextPlain))?.text;

  @override
  Future<void> writeText(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  @override
  Future<Object?> stamp() async => null;
}
