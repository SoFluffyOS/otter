import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/linux_programs.dart';

/// Runs a D-Bus session bus in Debian. Programs keep their settings through
/// it, and find the ones that are open already.
class SessionBus {
  SessionBus({
    required this.root,
    required this.runtimeFolder,
    required this.start,
    this.onReady,
    this.onEnded,
    this.log,
    this.settled = const Duration(seconds: 30),
  });

  /// The Linux root folder on the device.
  final String root;

  /// The device's folder that is `/run/user/0` in Debian.
  final String runtimeFolder;

  /// Hears the bus's socket on the device, each time one can be used.
  final void Function(String socket)? onReady;

  /// Hears when it ended, and nothing on it can be used any more.
  final void Function()? onEnded;

  /// Starts a command in Debian.
  final StartProgram start;
  final void Function(String message)? log;

  /// A bus that ran this long and ended had a crash, and starts again. One
  /// that ends sooner can't run here.
  final Duration settled;

  /// The command that runs it. Programs look for its socket in
  /// `DBUS_SESSION_BUS_ADDRESS`, which each of them is given.
  static const command =
      'exec dbus-daemon --session --nofork --nopidfile --nosyslog '
      '--address=unix:path=/run/user/0/bus';

  bool _running = false;
  bool _disposed = false;

  /// Whether Debian has it. Most programs with windows bring it along.
  bool get installed => File('$root/usr/bin/dbus-daemon').existsSync();

  /// Starts the bus if Debian has it and it isn't running.
  void check() {
    if (_running || _disposed || !installed) return;
    unawaited(_run());
  }

  Future<void> _run() async {
    _running = true;
    final time = Stopwatch()..start();
    final socket = File('$runtimeFolder/bus');
    try {
      // One from last time has nobody behind it.
      if (FileSystemEntity.typeSync(socket.path) !=
          FileSystemEntityType.notFound) {
        socket.deleteSync();
      }
      unawaited(_await(socket.path));
      final code = await start(command);
      log?.call('bus: ended with $code');
    } on Object catch (error) {
      log?.call('bus: $error');
      time.reset();
    }
    _running = false;
    if (!_disposed) onEnded?.call();
    if (time.elapsed >= settled) check();
  }

  /// Waits for the bus to open [socket].
  Future<void> _await(String socket) async {
    final ready = onReady;
    if (ready == null) return;
    for (var i = 0; i < 100 && _running && !_disposed; i++) {
      if (FileSystemEntity.typeSync(socket) != FileSystemEntityType.notFound) {
        return ready(socket);
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  /// Starts no other. The one that runs ends with Otter.
  void dispose() => _disposed = true;
}
