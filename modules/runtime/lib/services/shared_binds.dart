import 'dart:io';

import 'package:otter_runtime/services/debian_folders.dart';
import 'package:otter_runtime/services/shared_folders.dart';
import 'package:path/path.dart' as p;

/// PRoot's bindings that show [folders] in the Debian at [root], each in
/// [debianSharedFolder] under its name. Makes the folders they show at, so
/// that listing it finds them, and clears away those of folders that aren't
/// shared any more.
List<(String, String)> sharedBinds(String root, Iterable<HostFolder> folders) {
  final binds = <(String, String)>[];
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
    binds.add((folder.path, '$debianSharedFolder/$own'));
  }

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
