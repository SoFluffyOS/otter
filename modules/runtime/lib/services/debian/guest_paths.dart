import 'dart:io';

/// Paths inside a Linux root folder on the host, followed the way a chroot
/// would follow them: an absolute link starts again at the root and `..`
/// stops there. Nothing resolved here can point outside [root].
class GuestPaths {
  GuestPaths(this.root);

  /// The root folder on the host.
  final String root;
  final _folders = <String, List<String>>{};

  /// The host path for resolved guest [parts].
  String host(List<String> parts) =>
      parts.isEmpty ? root : '$root/${parts.join('/')}';

  /// [guest] with every link followed, as parts under the root; null when a
  /// part is missing and [create] is false. With [create], missing folders
  /// are made.
  List<String>? resolve(String guest, {bool create = false}) {
    final cached = _folders[guest];
    if (cached != null) return cached;
    final out = <String>[];
    final pending = guest.split('/');
    var hops = 0;
    while (pending.isNotEmpty) {
      final part = pending.removeAt(0);
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (out.isNotEmpty) out.removeLast();
        continue;
      }
      final path = host([...out, part]);
      switch (FileSystemEntity.typeSync(path, followLinks: false)) {
        case FileSystemEntityType.link:
          if (++hops > 40) {
            throw FileSystemException('Too many levels of links', path);
          }
          final target = Link(path).targetSync();
          if (target.startsWith('/')) out.clear();
          pending.insertAll(0, target.split('/'));
        case FileSystemEntityType.notFound:
          if (!create) return null;
          Directory(path).createSync();
          out.add(part);
        case FileSystemEntityType.directory:
          out.add(part);
        default:
          // A file in the middle of a path: only the last part may be one.
          if (pending.any((p) => p.isNotEmpty && p != '.')) {
            throw FileSystemException('Not a folder', path);
          }
          out.add(part);
      }
    }
    if (create) _folders[guest] = out;
    return out;
  }

  /// The host path of the folder that holds [guest], made if missing, and
  /// the last part of [guest].
  (String, String) parentOf(String guest) {
    final slash = guest.lastIndexOf('/');
    final parent = slash < 0 ? '' : guest.substring(0, slash);
    final name = guest.substring(slash + 1);
    return (host(resolve(parent, create: true)!), name);
  }

  /// Forgets what was resolved, after a link is made or removed.
  void forget() => _folders.clear();
}

/// [path] in the guest as the shell would show it: absolute, with no `.`,
/// `..` or doubled slashes.
String normalizeGuest(String path) {
  final out = <String>[];
  for (final part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (out.isNotEmpty) out.removeLast();
    } else {
      out.add(part);
    }
  }
  return '/${out.join('/')}';
}
