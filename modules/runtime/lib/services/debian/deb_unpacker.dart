import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:otter_runtime/services/debian/guest_paths.dart';

/// A file that isn't the archive it claims to be.
class BadArchiveException implements Exception {
  const BadArchiveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The members of an `ar` archive, such as a `.deb`, by name.
Map<String, Uint8List> readAr(Uint8List bytes) {
  const magic = '!<arch>\n';
  if (bytes.length < 8 || ascii.decode(bytes.sublist(0, 8)) != magic) {
    throw const BadArchiveException('Not an ar archive');
  }
  final members = <String, Uint8List>{};
  var at = 8;
  while (at + 60 <= bytes.length) {
    final header = latin1.decode(bytes.sublist(at, at + 60));
    if (header.substring(58, 60) != '`\n') {
      throw const BadArchiveException('Damaged ar header');
    }
    final name = header.substring(0, 16).trim().replaceAll(RegExp(r'/$'), '');
    final size = int.tryParse(header.substring(48, 58).trim());
    if (size == null || at + 60 + size > bytes.length) {
      throw const BadArchiveException('Damaged ar member');
    }
    members[name] = Uint8List.sublistView(bytes, at + 60, at + 60 + size);
    // Members start on even offsets.
    at += 60 + size + (size.isOdd ? 1 : 0);
  }
  return members;
}

/// The `data.tar` of a `.deb`, decompressed.
Uint8List debData(Uint8List deb) {
  final members = readAr(deb);
  for (final MapEntry(:key, :value) in members.entries) {
    if (!key.startsWith('data.tar')) continue;
    return switch (key) {
      'data.tar' => value,
      'data.tar.xz' => XZDecoder().decodeBytes(value, verify: true),
      'data.tar.zst' => ZstdDecoder().decodeBytes(value, verify: true),
      'data.tar.gz' => GZipDecoder().decodeBytes(value, verify: true),
      _ => throw BadArchiveException('Unsupported compression: $key'),
    };
  }
  throw const BadArchiveException('No data.tar in the package');
}

/// Writes packages' files into a Linux root folder, chroot-style: links are
/// followed inside the root, never on the host.
///
/// Hard links become copies: Android doesn't let apps make them. Modes are
/// set with batched `chmod` calls in [finish], since Dart can't set them.
class RootfsWriter {
  RootfsWriter(String root, {this.chmod = '/bin/chmod'})
    : paths = GuestPaths(root);

  final GuestPaths paths;

  /// The host's chmod.
  final String chmod;
  final _modes = <int, List<String>>{};

  /// Unpacks the `data.tar` of a `.deb` at [deb].
  void unpackDeb(String deb) => unpackTar(debData(File(deb).readAsBytesSync()));

  /// Unpacks the entries of [tar].
  void unpackTar(Uint8List tar) {
    final entries = TarDecoder().decodeBytes(tar, verify: true).files;
    // Hard links name an entry unpacked earlier: copy it once all are out.
    final hardLinks = <(String, String)>[];
    for (final entry in entries) {
      final name = normalizeGuest(entry.name).substring(1);
      if (name.isEmpty) continue;
      if (entry.isHardLink) {
        final target = normalizeGuest(
          '${_parentOf(name)}/${entry.symbolicLink}',
        );
        hardLinks.add((name, target.substring(1)));
      } else if (entry.isSymbolicLink) {
        _link(name, entry.symbolicLink!);
      } else if (entry.isDirectory) {
        paths.resolve(name, create: true);
      } else {
        _file(name, entry.readBytes() ?? Uint8List(0), entry.mode);
      }
    }
    for (final (name, target) in hardLinks) {
      final from = paths.resolve(target);
      if (from == null) continue;
      final source = File(paths.host(from));
      if (!source.existsSync()) continue;
      final mode = source.statSync().mode;
      _file(name, source.readAsBytesSync(), mode);
    }
  }

  static String _parentOf(String name) {
    final slash = name.lastIndexOf('/');
    return slash < 0 ? '' : name.substring(0, slash);
  }

  void _clear(String path) {
    switch (FileSystemEntity.typeSync(path, followLinks: false)) {
      case FileSystemEntityType.link:
        Link(path).deleteSync();
        paths.forget();
      case FileSystemEntityType.file:
        File(path).deleteSync();
      default:
    }
  }

  void _file(String name, List<int> bytes, int mode) {
    final (folder, base) = paths.parentOf(name);
    final path = '$folder/$base';
    if (FileSystemEntity.isDirectorySync(path)) return;
    _clear(path);
    File(path).writeAsBytesSync(bytes, flush: false);
    final permissions = mode & 0x1ff;
    // Plain files are left as Dart made them; programs need their bits.
    // dpkg sets every mode properly when it unpacks the package again.
    if (permissions & 0x49 != 0) (_modes[permissions] ??= []).add(path);
  }

  void _link(String name, String target) {
    final (folder, base) = paths.parentOf(name);
    final path = '$folder/$base';
    // A folder stays a folder, as merged-/usr links do when a package
    // ships the folder.
    if (FileSystemEntity.typeSync(path, followLinks: false) ==
        FileSystemEntityType.directory) {
      return;
    }
    _clear(path);
    Link(path).createSync(target);
    paths.forget();
  }

  /// Makes [name] a link to [target], as debootstrap's merged-/usr setup
  /// does before anything is unpacked.
  void link(String name, String target) => _link(name, target);

  /// Writes [text] to [name], replacing what was there.
  void write(String name, String text, {int mode = 0x1a4}) =>
      _file(name, utf8.encode(text), mode);

  /// Sets the modes gathered so far.
  void finish() {
    for (final MapEntry(key: mode, value: files) in _modes.entries) {
      for (var i = 0; i < files.length; i += 200) {
        final batch = files.sublist(i, (i + 200).clamp(0, files.length));
        final result = Process.runSync(chmod, [
          mode.toRadixString(8),
          ...batch,
        ]);
        if (result.exitCode != 0) {
          throw FileSystemException('chmod failed: ${result.stderr}');
        }
      }
    }
    _modes.clear();
  }
}
