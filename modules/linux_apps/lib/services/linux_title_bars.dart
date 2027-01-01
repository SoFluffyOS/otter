import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/linux_programs.dart';
import 'package:otter_linux_apps/services/own_files.dart';

/// Gives the title bars that GTK programs and Firefox draw themselves the
/// buttons Otter's have. GNOME's default, which they go by, has only the
/// one that closes.
class LinuxTitleBars {
  LinuxTitleBars({required this.root, required this.start, this.log});

  /// The Linux root folder on the device.
  final String root;

  /// Starts a command in Debian.
  final StartProgram start;

  /// Hears when it can't be set up.
  final void Function(String message)? log;

  static const _folder = 'usr/share/glib-2.0/schemas';
  static const _path = '$_folder/90_otter.gschema.override';

  /// A default, so that a person's own choice still counts.
  static const text =
      '''
$ownFileMark
[org.gnome.desktop.wm.preferences]
button-layout='appmenu:minimize,maximize,close'
''';

  /// What makes programs see it, as apt does after it changes a default.
  static const compile =
      'for each in /usr/lib/*/glib-2.0/glib-compile-schemas; do '
      'exec "\$each" /$_folder; done';

  /// Sets it up once Debian has the setting.
  void check() {
    final setting = File(
      '$root/$_folder/org.gnome.desktop.wm.preferences.gschema.xml',
    );
    if (!setting.existsSync()) return;
    try {
      if (!writeOwnFile(root, _path, text)) return;
      unawaited(start(compile).catchError((Object _) => 1));
    } on FileSystemException catch (error) {
      log?.call('title bars: ${error.osError?.message}');
    }
  }
}
