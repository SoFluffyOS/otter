import 'dart:io';

import 'package:otter_runtime/services/debian_folders.dart';
import 'package:otter_runtime/services/shared_folders.dart';
import 'package:path/path.dart' as p;

/// Where each of [folders] shows in Debian: in [debianSharedFolder] under
/// its name, as pairs of the device's path and Debian's. One that is gone is
/// left out.
List<(String, String)> sharedPaths(Iterable<HostFolder> folders) {
  final paths = <(String, String)>[];
  final names = <String>{};
  for (final folder in folders) {
    // A card may be out of the phone. PRoot takes a colon for the end of a
    // path.
    if (folder.path.contains(':') || !Directory(folder.path).existsSync()) {
      continue;
    }
    final name = folder.name.replaceAll(RegExp('[:/]'), ' ').trim();
    var own = name;
    for (var number = 2; !names.add(own); number++) {
      own = '$name $number';
    }
    paths.add((folder.path, '$debianSharedFolder/$own'));
  }
  return paths;
}

/// What the Debian at [root] calls [hostPath] of the device, or null when
/// it's neither Debian's own nor in one of the shared [folders].
String? debianPath(String hostPath, String root, Iterable<HostFolder> folders) {
  // A folder in another one shared goes by its own name.
  (String, String)? nearest;
  for (final (host, guest) in [(root, '/'), ...sharedPaths(folders)]) {
    if (!p.equals(host, hostPath) && !p.isWithin(host, hostPath)) continue;
    if (nearest == null || host.length > nearest.$1.length) {
      nearest = (host, guest);
    }
  }
  if (nearest == null) return null;
  final (host, guest) = nearest;
  if (p.equals(host, hostPath)) return guest;
  return p.posix.joinAll([guest, ...p.split(p.relative(hostPath, from: host))]);
}

/// The device's path of what Debian calls [path], by [folders]: pairs of the
/// device's path and Debian's. Null for what the system itself makes up, as
/// in `/proc`, and for a path that isn't whole.
String? devicePath(String path, Iterable<(String, String)> folders) {
  if (!p.posix.isAbsolute(path)) return null;
  final whole = p.posix.normalize(path);
  (String, String)? nearest;
  for (final (host, guest) in [
    ...folders,
    for (final system in const ['/dev', '/proc', '/sys']) ('', system),
  ]) {
    if (whole != guest && !p.posix.isWithin(guest, whole)) continue;
    if (nearest == null || guest.length > nearest.$2.length) {
      nearest = (host, guest);
    }
  }
  if (nearest == null || nearest.$1.isEmpty) return null;
  final (host, guest) = nearest;
  if (whole == guest) return host;
  return p.joinAll([
    host,
    ...p.posix.split(p.posix.relative(whole, from: guest)),
  ]);
}

/// PRoot's bindings that show [folders] in the Debian at [root], each in
/// [debianSharedFolder] under its name. Makes the folders they show at, so
/// that listing it finds them, and clears away those of folders that aren't
/// shared any more.
List<(String, String)> sharedBinds(String root, Iterable<HostFolder> folders) {
  final binds = sharedPaths(folders);
  final names = {for (final (_, guest) in binds) p.posix.basename(guest)};

  // The device's folders aren't in here: PRoot only shows them.
  final shown = Directory(
    p.join(root, p.relative(debianSharedFolder, from: '/')),
  );
  try {
    for (final name in names) {
      Directory(p.join(shown.path, name)).createSync(recursive: true);
    }
    if (shown.existsSync()) {
      for (final old in shown.listSync(followLinks: false)) {
        if (old is Directory && !names.contains(p.basename(old.path))) {
          _deleteEmpty(old);
        }
      }
      if (names.isEmpty) _deleteEmpty(shown);
    }
  } on FileSystemException {
    // They still show when asked for by name.
  }
  return binds;
}

/// Not recursive, so what the person put there stays.
void _deleteEmpty(Directory folder) {
  try {
    folder.deleteSync();
  } on FileSystemException {
    // Not empty.
  }
}
