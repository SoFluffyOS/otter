import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:otter_linux_apps/services/linux_programs.dart';

/// Opens the web and mail links of Linux programs with the device's apps.
///
/// Debian gets an `xdg-open` of Otter's, and is told that it opens such
/// links. It leaves each in a folder Otter watches.
class LinuxLinks {
  LinuxLinks({
    required this.root,
    required this.runtimeFolder,
    required this.start,
    required this.open,
    this.log,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The Linux root folder on the device.
  final String root;

  /// The device's folder that is `/run/user/0` in Debian.
  final String runtimeFolder;

  /// Starts a command in Debian.
  final StartProgram start;

  /// Opens a link on the device.
  final FutureOr<void> Function(Uri link) open;

  /// Hears when links can't be taken; never a link.
  final void Function(String message)? log;
  final DateTime Function() _clock;

  /// A program in a loop can't flood the device: no more than this many
  /// links open [within] so long, and the rest are dropped.
  static const limit = 5;
  static const within = Duration(seconds: 10);

  /// Longer links aren't opened: they aren't for a browser.
  static const longest = 16 * 1024;

  static const _name = 'otter-links';

  /// The line by which Otter knows its own files: a person's own stay.
  static const _mark = '# Written by Otter, which replaces it.';

  /// What opens links in Debian. A browser the person installed there and
  /// made the default, which programs note in `~/.config/mimeapps.list`,
  /// stays it. Without Otter's `BROWSER`, the real `xdg-open` can't come
  /// back here.
  static const script =
      '''
#!/bin/sh
$_mark
# Opens web and mail links with the device's apps, and leaves the rest to
# Debian's own xdg-open.
links=/run/user/0/$_name
link=\${1-}
case \$link in
  http:* | https:* | mailto:*)
    if [ -x /usr/bin/xdg-open ] && grep -qs \\
      "^x-scheme-handler/\${link%%:*}=" "\$HOME/.config/mimeapps.list"; then
      exec env -u BROWSER /usr/bin/xdg-open "\$@"
    fi
    file=\$(mktemp "\$links/.XXXXXXXX") || exit 4
    printf %s "\$link" > "\$file" && exec mv "\$file" "\$links/\${file##*/.}"
    exit 4
    ;;
esac
[ -x /usr/bin/xdg-open ] && exec env -u BROWSER /usr/bin/xdg-open "\$@"
echo 'xdg-open: Otter opens web and mail links.' \\
  'For files too: apt install xdg-utils' >&2
exit 3
''';

  static const _entry =
      '''
$_mark
[Desktop Entry]
Type=Application
Name=Otter
Exec=/usr/local/bin/xdg-open %u
NoDisplay=true
MimeType=x-scheme-handler/http;x-scheme-handler/https;x-scheme-handler/mailto;
''';

  static const _defaults =
      '''
$_mark
[Default Applications]
x-scheme-handler/http=otter-links.desktop
x-scheme-handler/https=otter-links.desktop
x-scheme-handler/mailto=otter-links.desktop
''';

  StreamSubscription<FileSystemEvent>? _watch;
  final _opened = <DateTime>[];
  bool _disposed = false;

  /// Sets Debian up, if it's there, and takes links from then on.
  void check() {
    if (_disposed || !Directory('$root/usr/local').existsSync()) return;
    try {
      _write('usr/local/share/applications/otter-links.desktop', _entry);
      _write('usr/local/share/applications/mimeapps.list', _defaults);
      if (_write('usr/local/bin/xdg-open', script)) {
        unawaited(
          start('chmod 755 /usr/local/bin/xdg-open').catchError((Object _) {
            return 1;
          }),
        );
      }
      _listen();
    } on FileSystemException catch (error) {
      log?.call('links: ${error.osError?.message}');
    }
  }

  /// Writes Otter's own file at [path]. False when it's there, or the
  /// person has one.
  bool _write(String path, String text) {
    final file = File('$root/$path');
    if (file.existsSync()) {
      final now = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
      if (now == text || !now.contains(_mark)) return false;
    }
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(text);
    return true;
  }

  void _listen() {
    if (_watch != null) return;
    final folder = Directory('$runtimeFolder/$_name')
      ..createSync(recursive: true);
    // Nobody waits any more for a link from last time.
    for (final old in folder.listSync(followLinks: false)) {
      old.deleteSync(recursive: true);
    }
    _watch = folder.watch().listen(
      (_) => _take(folder),
      onError: (Object error) => log?.call('links: ${error.runtimeType}'),
    );
  }

  void _take(Directory folder) {
    if (_disposed) return;
    try {
      for (final file in folder.listSync(followLinks: false)) {
        // One that starts with a dot is still being written.
        if (file is! File || file.uri.pathSegments.last.startsWith('.')) {
          continue;
        }
        final text = file.lengthSync() <= longest
            ? utf8.decode(file.readAsBytesSync(), allowMalformed: true)
            : '';
        file.deleteSync();
        if (linkIn(text) case final link? when _mayOpen()) {
          unawaited(Future.sync(() => open(link)).catchError((Object _) {}));
        }
      }
    } on FileSystemException {
      // Debian is being removed.
    }
  }

  bool _mayOpen() {
    final now = _clock();
    _opened.removeWhere((time) => now.difference(time) >= within);
    if (_opened.length >= limit) return false;
    _opened.add(now);
    return true;
  }

  /// The link [text] is, if it's one the device's apps may get from a
  /// program: to the web, or to write a mail.
  static Uri? linkIn(String text) {
    final link = Uri.tryParse(text.trim());
    return switch (link?.scheme) {
      'http' || 'https' when link!.host.isNotEmpty => link,
      'mailto' when link!.path.isNotEmpty => link,
      _ => null,
    };
  }

  Future<void> dispose() async {
    _disposed = true;
    await _watch?.cancel();
  }
}
