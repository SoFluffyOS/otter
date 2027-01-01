import 'dart:async';
import 'dart:io';

import 'package:otter_linux_apps/services/linux_programs.dart';
import 'package:otter_linux_apps/services/own_files.dart';

/// Lets VLC start in Debian, by a `vlc` of Otter's that comes before
/// Debian's own.
///
/// VLC ends when it's root, as everyone is under PRoot. So what runs is a
/// copy of its small starter that asks for another number, which is never
/// 0. And it finds its plugins by where the system says its library is,
/// which is the device's path, so it's told.
class LinuxVlc {
  LinuxVlc({required this.root, required this.start, this.log});

  /// The Linux root folder on the device.
  final String root;

  /// Starts a command in Debian.
  final StartProgram start;

  /// Hears when it can't be set up.
  final void Function(String message)? log;

  static const _path = 'usr/local/bin/vlc';

  /// The copy has the time of the one it's from, as an update may bring one
  /// that is older than the copy.
  static const script =
      r'''
#!/bin/sh
'''
      '$ownFileMark\n'
      r'''
# VLC doesn't start as root, as everyone is here, nor find its plugins.
real=/usr/bin/vlc
copy=/usr/local/lib/otter/vlc
if [ ! -x "$real" ]; then
  echo 'vlc: not installed. Install it with: apt install vlc' >&2
  exit 127
fi
if [ ! -x "$copy" ] || [ "$real" -nt "$copy" ] || [ "$real" -ot "$copy" ]; then
  mkdir -p "${copy%/*}" &&
    sed 's/geteuid/getppid/' "$real" > "$copy.$$" &&
    chmod 755 "$copy.$$" &&
    touch -r "$real" "$copy.$$" &&
    mv "$copy.$$" "$copy" || exit 126
fi
for folder in /usr/lib/*/vlc/plugins; do
  export VLC_PLUGIN_PATH="${VLC_PLUGIN_PATH:-$folder}"
done
export VLC_DATA_PATH="${VLC_DATA_PATH:-/usr/share/vlc}"
exec "$copy" "$@"
''';

  /// Sets it up once VLC is installed.
  void check() {
    if (!File('$root/usr/bin/vlc').existsSync()) return;
    try {
      if (!writeOwnFile(root, _path, script)) return;
      unawaited(start('chmod 755 /$_path').catchError((Object _) => 1));
    } on FileSystemException catch (error) {
      log?.call('vlc: ${error.osError?.message}');
    }
  }
}
