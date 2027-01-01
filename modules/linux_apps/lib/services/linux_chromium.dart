import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/own_files.dart';

/// Chromium, and what is built on it, refuses to run as root while its
/// sandbox is on, and everyone is root under PRoot. Settings → Linux can
/// turn the sandbox off.
class LinuxChromium {
  LinuxChromium({required this.root, this.log});

  /// The Linux root folder on the device.
  final String root;

  /// Hears when it can't be set up.
  final void Function(String message)? log;

  /// What [exitOf] gives for a program that refused to run as root. No
  /// program ends with it.
  static const refused = -4096;

  static const _path = 'etc/chromium.d/otter';

  /// Debian's Chromium reads its flags from files in that folder. Programs
  /// built with Electron or Qt go by a variable of their own, which comes
  /// with this one.
  static const script =
      '''
$ownFileMark
# Settings → Linux → Chromium without its sandbox, in Otter.
if [ -n "\$OTTER_CHROMIUM_NO_SANDBOX" ]; then
  export CHROMIUM_FLAGS="\$CHROMIUM_FLAGS --no-sandbox"
fi
''';

  /// Sets it up once Chromium is installed.
  void check() {
    if (!Directory('$root/etc/chromium.d').existsSync()) return;
    try {
      writeOwnFile(root, _path, script);
    } on FileSystemException catch (error) {
      log?.call('chromium: ${error.osError?.message}');
    }
  }

  /// The exit code of a program that prints [lines], or [refused] when it
  /// said that it doesn't run as root with its sandbox.
  static Future<int> exitOf(Stream<String> lines, Future<int> exitCode) async {
    var said = false;
    final heard = lines.listen((line) {
      said |= line.contains('without --no-sandbox is not supported');
    }, onError: (Object _) {});
    try {
      final code = await exitCode;
      return said && code != 0 ? refused : code;
    } finally {
      unawaited(heard.cancel());
    }
  }
}
