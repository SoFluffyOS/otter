import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:otter/wiring/platform_files.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:path/path.dart' as p;

/// Notes in the folder Files shows them in, or null where Files shows no
/// real one.
NoteStore? loadPlatformNotes(PlatformFiles? files) => switch (files?.notes) {
  final folder? => FolderNotes(folder),
  null => null,
};

/// Notes as text files in the folder at [path], which is made for the first
/// one.
class FolderNotes implements NoteStore {
  FolderNotes(this.path, {this.pause = const Duration(seconds: 1)});

  final String path;

  /// How long typing goes on before it's written.
  final Duration pause;

  /// A larger file opens in Files' preview instead.
  static const _largest = 1024 * 1024;

  @override
  String get folder => p.basename(path);

  @override
  bool isNote(String path) =>
      p.equals(p.dirname(path), this.path) &&
      p.extension(path).toLowerCase() == '.txt' &&
      !p.basename(path).startsWith('.');

  @override
  List<NoteInfo> recent() {
    final found = <(NoteInfo, DateTime)>[];
    try {
      for (final file in Directory(path).listSync()) {
        if (!isNote(file.path)) continue;
        final stat = file.statSync();
        if (stat.type != FileSystemEntityType.file) continue;
        found.add((
          NoteInfo(file.path, p.basenameWithoutExtension(file.path)),
          stat.modified,
        ));
      }
    } on FileSystemException {
      // No note yet, or no access: nothing to show.
    }
    found.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (note, _) in found) note];
  }

  @override
  Future<KeptNote?> open(String id) async {
    try {
      final file = File(id);
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file || stat.size > _largest) {
        return null;
      }
      final written = utf8.decode(await file.readAsBytes());
      return _FileNote(this, written, file: file, seen: stat);
    } on FileSystemException {
      return null;
    } on FormatException {
      // Not text, or text of a kind that saving would change.
      return null;
    }
  }

  @override
  KeptNote create() => _FileNote(this, '');
}

class _FileNote implements KeptNote {
  _FileNote(this._store, String written, {this._file, FileStat? seen})
    : _windows = written.contains('\r\n'),
      text = written.replaceAll('\r\n', '\n') {
    _now = _written = text;
    _look(seen);
    // A person who gave the file another name keeps that.
    final name = noteName(text);
    _follows =
        _file == null ||
        name == null ||
        _isNamed(p.basenameWithoutExtension(_file!.path), name);
  }

  /// Whether [file] is [name], or that with a number.
  static bool _isNamed(String file, String name) =>
      file == name ||
      file.startsWith('$name ') &&
          int.tryParse(file.substring(name.length + 1)) != null;

  final FolderNotes _store;

  /// Whether its lines end as Windows' Notepad writes them.
  final bool _windows;

  @override
  final String text;

  File? _file;

  /// The text now, and what the file has.
  late String _now, _written;

  /// Whether the file's name follows the first line.
  late bool _follows;

  /// The file as this note last left it, to notice others' changes.
  (DateTime, int)? _seen;
  void _look(FileStat? stat) =>
      _seen = stat == null ? null : (stat.modified, stat.size);

  final _kept = ValueNotifier(true);
  Timer? _timer;
  Future<void>? _saving;
  bool _closed = false;

  @override
  String? get id => _file?.path;

  @override
  ValueListenable<bool> get kept => _kept;

  @override
  void change(String text) {
    if (_closed) return;
    _now = text;
    // Not anew with each letter, or it would never save while one types.
    _timer ??= Timer(_store.pause, flush);
  }

  @override
  Future<bool> flush() async {
    _timer?.cancel();
    _timer = null;
    // One at a time: the last one may still write an older text.
    while (_saving != null) {
      await _saving;
    }
    if (_now == _written) return true;
    final saving = _save(_now);
    // Who waits for its turn doesn't care how this one went.
    _saving = saving.then((_) {}, onError: (_) {});
    try {
      await saving;
      if (!_closed) _kept.value = true;
      return true;
    } on FileSystemException {
      if (!_closed) {
        _kept.value = false;
        // Perhaps there is room again by then.
        _timer ??= Timer(_store.pause * 10, flush);
      }
      return false;
    } finally {
      _saving = null;
    }
  }

  Future<void> _save(String text) async {
    // Someone else changed, moved or deleted the file: that stays as it is,
    // and this text gets a file of its own.
    if (_file != null && !await _isMine()) {
      _file = null;
      _follows = true;
    }
    final name = noteName(text);
    var file = _file;
    if (file == null) {
      if (name == null) {
        _written = text;
        return;
      }
      file = await _reserve(name);
    } else if (_follows && name != null) {
      final now = p.basenameWithoutExtension(file.path);
      if (!_isNamed(now, name)) {
        final next = p.join(_store.path, '$name.txt');
        // Where capitals make no difference, the name is taken by this very
        // file.
        if (await File(next).exists() &&
            await FileSystemEntity.identical(file.path, next)) {
          file = _file = await file.rename(next);
        } else {
          file = await _reserve(name);
        }
      }
    }

    // Beside it first, so a full disk or a dead battery leaves the old text.
    final beside = File(
      p.join(
        _store.path,
        '.${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}',
      ),
    );
    try {
      await beside.writeAsString(
        _windows ? text.replaceAll('\n', '\r\n') : text,
        flush: true,
      );
      await beside.rename(file.path);
    } on FileSystemException {
      await _drop(beside);
      if (file.path != _file?.path) await _drop(file);
      rethrow;
    }
    final old = _file;
    _file = file;
    _written = text;
    _look(await file.stat());
    if (old != null && !p.equals(old.path, file.path)) await _drop(old);
  }

  /// Whether the file is as this note left it.
  Future<bool> _isMine() async {
    final stat = await _file!.stat();
    if (stat.type != FileSystemEntityType.file) return false;
    if ((stat.modified, stat.size) == _seen) return true;
    try {
      final now = utf8.decode(await _file!.readAsBytes());
      return now.replaceAll('\r\n', '\n') == _written;
    } on FormatException {
      return false;
    }
  }

  /// An empty file for a note called [name], with a number if there is one
  /// already.
  Future<File> _reserve(String name) async {
    await Directory(_store.path).create(recursive: true);
    for (var number = 1; ; number++) {
      final file = File(
        p.join(_store.path, number == 1 ? '$name.txt' : '$name $number.txt'),
      );
      if (await file.exists()) continue;
      try {
        return await file.create(exclusive: true);
      } on PathExistsException {
        continue;
      }
    }
  }

  static Future<void> _drop(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      // It stays, which loses nothing.
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    await flush();
    _closed = true;
    _timer?.cancel();
    if (_file case final file?
        when _now.trim().isEmpty && _written == _now && await _isMine()) {
      await _drop(file);
    }
    _kept.dispose();
  }
}
