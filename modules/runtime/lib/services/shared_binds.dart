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
  _nameFolders(root, binds);
  return binds;
}

/// The folders Linux programs know by what is in them, with the names
/// Android and computers give them.
const _kinds = {
  'DOWNLOAD': ['Download', 'Downloads'],
  'DOCUMENTS': ['Documents'],
  'PICTURES': ['Pictures'],
  'MUSIC': ['Music'],
  'VIDEOS': ['Movies', 'Videos'],
};

/// By this line Otter knows its own file: a person's own stays.
const _ownMark = '# Written by Otter, which replaces it.';

/// Tells programs in the Debian at [root] which of the folders in [binds]
/// is for downloads, pictures and so on. Their file windows list those, and
/// browsers save to the first.
void _nameFolders(String root, List<(String, String)> binds) {
  final lines = [
    for (final MapEntry(key: kind, value: names) in _kinds.entries)
      if (_folderFor(names, binds) case final folder?)
        'XDG_${kind}_DIR="$folder"',
  ];
  final file = File(
    p.join(root, p.relative(debianHome, from: '/'), '.config/user-dirs.dirs'),
  );
  try {
    final now = file.existsSync() ? file.readAsStringSync() : null;
    if (now != null && !now.startsWith(_ownMark)) return;
    final text = '$_ownMark\n${lines.join('\n')}\n';
    if (lines.isEmpty) {
      if (now != null) file.deleteSync();
    } else if (now != text) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(text);
    }
  } on FileSystemException {
    // Programs use folders of their own.
  }
}

/// Where the first folder with one of [names] is in Debian: shared by
/// itself, or else inside one that is, such as the phone's whole storage.
String? _folderFor(List<String> names, List<(String, String)> binds) {
  for (final name in names) {
    for (final (_, guest) in binds) {
      if (p.posix.basename(guest) == name) return guest;
    }
  }
  for (final name in names) {
    for (final (host, guest) in binds) {
      // The file has a path in quotes, as a shell reads it.
      if (guest.contains(RegExp(r'["$`\\]'))) continue;
      if (Directory(p.join(host, name)).existsSync()) return '$guest/$name';
    }
  }
  return null;
}

/// Not recursive, so what the person put there stays.
void _deleteEmpty(Directory folder) {
  try {
    folder.deleteSync();
  } on FileSystemException {
    // Not empty.
  }
}
