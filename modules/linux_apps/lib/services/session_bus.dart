import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/linux_programs.dart';

/// Runs a D-Bus session bus in Debian. Programs keep their settings through
/// it, and find the ones that are open already.
class SessionBus {
  SessionBus({
    required this.root,
    required this.start,
    this.log,
    this.settled = const Duration(seconds: 30),
  });

  /// The Linux root folder on the device.
  final String root;

  /// Starts a command in Debian.
  final StartProgram start;
  final void Function(String message)? log;

  /// A bus that ran this long and ended had a crash, and starts again. One
  /// that ends sooner can't run here.
  final Duration settled;

  /// The command that runs it. Programs look for its socket in
  /// `DBUS_SESSION_BUS_ADDRESS`, which each of them is given.
  static const command =
      'mkdir -p /run/user/0 && rm -f /run/user/0/bus && '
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
    try {
      final code = await start(command);
      log?.call('bus: ended with $code');
    } on Object catch (error) {
      log?.call('bus: $error');
      time.reset();
    }
    _running = false;
    if (time.elapsed >= settled) check();
  }

  /// Starts no other. The one that runs ends with Otter.
  void dispose() => _disposed = true;
}
