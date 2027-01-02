import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/services/linux_programs.dart';
import 'package:otter_linux_apps/services/x11/connection.dart';

/// Runs Xwayland in Debian, at display `:0`, so programs that only speak
/// X11 show their windows, and manages those windows.
class XwaylandHost {
  XwaylandHost({
    required this.root,
    required this.start,
    required this.compositor,
    this.log,
  });

  /// The Linux root folder on the device.
  final String root;

  /// Starts a command in Debian.
  final StartProgram start;

  /// The compositor whose window manager handles X windows.
  final LinuxCompositor compositor;

  final void Function(String message)? log;

  /// The command that runs it: rootless, so each X window gets a surface
  /// of its own, drawing in shared memory, and off the network.
  ///
  /// PRoot's shared memory is between the programs it started together, and
  /// Xwayland is by itself. Offered it, VLC's video would stay black.
  static const command =
      'exec Xwayland :0 -rootless -shm -nolisten tcp -extension MIT-SHM';

  /// How long Xwayland has to make its socket.
  static const startup = Duration(seconds: 20);

  bool _running = false;
  bool _disposed = false;
  Socket? _socket;
  X11Connection? _connection;

  /// Whether Debian has Xwayland.
  bool get installed => File('$root/usr/bin/Xwayland').existsSync();

  /// Whether X programs can show windows now.
  bool get ready => compositor.xwm != null;

  String get _socketPath => '$root/tmp/.X11-unix/X0';

  /// Starts Xwayland if Debian has it and it isn't running.
  void check() {
    if (_running || _disposed || !installed) return;
    unawaited(_run());
  }

  Future<void> _run() async {
    _running = true;
    final started = DateTime.now();
    // A socket or lock left by an earlier run would stop it.
    for (final stale in ['$root/tmp/.X0-lock', _socketPath]) {
      try {
        File(stale).deleteSync();
      } on FileSystemException {
        // Not there.
      }
    }
    var ended = false;
    final run = start(command).whenComplete(() => ended = true);
    try {
      await _connect(() => ended);
    } on Object catch (error) {
      log?.call('X: not managed: $error');
    }
    final code = await run.catchError((Object _) => -1);
    log?.call('X: Xwayland ended with $code');
    await _disconnect();
    _running = false;
    // Started again after a crash, but not after one at startup.
    if (!_disposed &&
        DateTime.now().difference(started) > const Duration(seconds: 30)) {
      check();
    }
  }

  Future<void> _connect(bool Function() ended) async {
    final deadline = DateTime.now().add(startup);
    // A socket isn't a file to `File.existsSync`.
    while (FileSystemEntity.typeSync(_socketPath, followLinks: false) ==
        FileSystemEntityType.notFound) {
      if (ended() || _disposed) return;
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('no X socket', startup);
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final connection = await Socket.connect(
      InternetAddress(_socketPath, type: InternetAddressType.unix),
      0,
    );
    _socket = connection;
    final x = await X11Connection.connect(connection, connection.add);
    _connection = x;
    if (_disposed) return _disconnect();
    await compositor.manageX(x);
  }

  Future<void> _disconnect() async {
    await compositor.xwm?.close();
    await _connection?.close();
    _connection = null;
    _socket?.destroy();
    _socket = null;
  }

  /// Stops managing X windows. Xwayland ends with Otter.
  Future<void> dispose() async {
    _disposed = true;
    await _disconnect();
  }
}
