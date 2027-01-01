import 'dart:io';

import 'package:fluffy_game_controls/fluffy_game_controls.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps each game's controls in a file of its own, in Otter's folder.
class FileGameLayouts implements GameLayoutStore {
  FileGameLayouts({Future<Directory> Function()? support})
    : _support = support ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _support;

  Future<File> _file(String app) async =>
      File(p.join((await _support()).path, 'game_controls', '$app.json'));

  @override
  Future<String?> read(String app) async {
    try {
      return await (await _file(app)).readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String app, String layout) async {
    final file = await _file(app);
    await file.parent.create(recursive: true);
    // Whole or not at all, so a failed write leaves the old one.
    final next = File('${file.path}.new');
    await next.writeAsString(layout, flush: true);
    await next.rename(file.path);
  }

  @override
  Future<void> delete(String app) async {
    try {
      await (await _file(app)).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
