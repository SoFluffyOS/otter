import 'dart:io';
import 'dart:isolate';

/// Deletes [path] and everything in it, links but not what they lead to.
/// Folders that were left read-only are opened first, with [chmod].
Future<void> removeTree(String path, {String? chmod}) async {
  if (!await Directory(path).exists()) return;
  final tool = chmod ?? hostChmod();
  if (!Platform.isWindows) await _unlock(path, tool);
  await Directory(path).delete(recursive: true);
}

/// The host's own `chmod`, as Dart can't set modes itself.
String hostChmod() =>
    File('/system/bin/chmod').existsSync() ? '/system/bin/chmod' : '/bin/chmod';

Future<void> _unlock(String path, String chmod) => Isolate.run(() {
  final locked = <String>[];
  void open(Directory folder) {
    final mode = folder.statSync().mode & 0x1ff;
    if (mode & 0x1c0 != 0x1c0) locked.add(folder.path);
  }

  open(Directory(path));
  try {
    for (final entry in Directory(
      path,
    ).listSync(recursive: true, followLinks: false)) {
      if (entry is Directory) open(entry);
    }
  } on FileSystemException {
    // A folder that can't be listed is opened below and deleted anyway.
  }
  for (var i = 0; i < locked.length; i += 200) {
    final batch = locked.sublist(i, (i + 200).clamp(0, locked.length));
    Process.runSync(chmod, ['u+rwx', ...batch]);
  }
});
