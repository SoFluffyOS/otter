import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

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

  /// A larger file opens in another program, or in Files' preview.
  static const _largest = 512 * 1024;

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
      final read = await _read(file, stat);
      if (read == null) return null;
      return _FileNote(
        this,
        read.text,
        file: file,
        seen: stat,
        marked: read.marked,
        isNote: isNote(id),
      );
    } on FileSystemException {
      return null;
    }
  }

  /// What [file] has, or null when it's too large or not text that saving
  /// would leave as it is.
  static Future<({String text, bool marked})?> _read(
    File file,
    FileStat stat,
  ) async {
    if (stat.type != FileSystemEntityType.file || stat.size > _largest) {
      return null;
    }
    final bytes = await file.readAsBytes();
    try {
      final text = utf8.decode(bytes);
      return text.contains('\x00')
          ? null
          : (text: text, marked: _isMarked(bytes));
    } on FormatException {
      return null;
    }
  }

  @override
  KeptNote create() => _FileNote(this, '');
}

/// What some Windows programs begin a text file with, to say it's UTF-8.
/// Decoding leaves it out.
const _mark = [0xef, 0xbb, 0xbf];
bool _isMarked(List<int> bytes) =>
    bytes.length >= 3 && listEquals(bytes.sublist(0, 3), _mark);

class _FileNote implements KeptNote {
  _FileNote(
    this._store,
    String written, {
    this._file,
    FileStat? seen,
    this._marked = false,
    bool isNote = true,
  }) : _windows = _isWindows(written),
       fileName = isNote ? null : ValueNotifier(p.basename(_file!.path)),
       text = written.replaceAll('\r\n', '\n') {
    _now = _written = text;
    _look(seen);
    _follows = _isNamedAfter(text);
  }

  static bool _isWindows(String written) =>
      '\r\n'.allMatches(written).length * 2 > '\n'.allMatches(written).length;

  /// Whether the file has the name [text] gives it. A person who gave it
  /// another keeps that.
  bool _isNamedAfter(String text) {
    final name = noteName(text);
    return _file == null ||
        name == null ||
        _isNamed(p.basenameWithoutExtension(_file!.path), name);
  }

  /// Whether [file] is [name], or that with a number.
  static bool _isNamed(String file, String name) =>
      file == name ||
      file.startsWith('$name ') &&
          int.tryParse(file.substring(name.length + 1)) != null;

  final FolderNotes _store;

  /// Whether its lines, or most of them, end as Windows' Notepad writes them.
  bool _windows;

  /// Whether its file begins with [_mark].
  bool _marked;

  @override
  final ValueNotifier<String>? fileName;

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

  /// Follows the folder of its file while someone listens.
  late final _elsewhere = StreamController<String>.broadcast(
    sync: true,
    onListen: _watch,
    onCancel: _unwatch,
  );
  StreamSubscription<FileSystemEvent>? _events;
  String? _watched;
  Timer? _checking;

  @override
  Stream<String> get elsewhere => _elsewhere.stream;

  void _watch() {
    final file = _file;
    if (file == null || _closed || !_elsewhere.hasListener) return;
    try {
      // A link's own folder doesn't hear of changes to what it leads to.
      final real = file.resolveSymbolicLinksSync();
      if (real == _watched) return;
      _unwatch();
      _watched = real;
      _events = File(real).parent.watch().listen(
        (event) {
          final paths = [
            event.path,
            if (event is FileSystemMoveEvent) ?event.destination,
          ];
          if (!paths.any((path) => p.basename(path) == p.basename(real))) {
            return;
          }
          // A program may write a file in several steps.
          _checking?.cancel();
          _checking = Timer(_settled, () => unawaited(_check()));
        },
        onError: (Object _) => _unwatch(),
        onDone: _unwatch,
      );
    } on FileSystemException {
      // It is gone, or can't be watched: saving still notices.
    }
  }

  static const _settled = Duration(milliseconds: 200);

  void _unwatch() {
    unawaited(_events?.cancel());
    _events = null;
    _watched = null;
    _checking?.cancel();
  }

  /// Takes the text another program wrote, unless something typed here waits
  /// to be written: saving keeps both then.
  Future<void> _check() async {
    while (_saving != null) {
      await _saving;
    }
    final file = _file;
    if (_closed || file == null || _now != _written) return;
    final taking = _take(file);
    _saving = taking;
    try {
      await taking;
    } finally {
      _saving = null;
    }
  }

  Future<void> _take(File file) async {
    try {
      final stat = await file.stat();
      if ((stat.modified, stat.size) == _seen) return;
      final read = await FolderNotes._read(file, stat);
      if (read == null || _closed || _now != _written) return;
      _look(stat);
      final text = read.text.replaceAll('\r\n', '\n');
      if (text == _written) return;
      _windows = _isWindows(read.text);
      _marked = read.marked;
      _now = _written = text;
      _follows = _isNamedAfter(text);
      _elsewhere.add(text);
    } on FileSystemException {
      // It is gone, or comes back in a moment.
    }
  }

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
      if (!_closed) {
        _kept.value = true;
        // It may be another file now.
        _watch();
      }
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
    if (fileName != null) return _saveFile(text);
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
      await beside.writeAsBytes(_bytes(text), flush: true);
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

  List<int> _bytes(String text) => [
    if (_marked) ..._mark,
    ...utf8.encode(_windows ? text.replaceAll('\n', '\r\n') : text),
  ];

  /// Writes [text] into the file, which stays the same one: a program that
  /// may be run still may, and a link still leads to it.
  Future<void> _saveFile(String text) async {
    final old = _file!;
    final mine = await _isMine();
    // Someone else changed it: that stays, and this goes beside it.
    final file = mine
        ? old
        : await _free(
            old.parent.path,
            p.basenameWithoutExtension(old.path),
            p.extension(old.path),
          );
    try {
      await _overwrite(file, _bytes(text));
    } on FileSystemException {
      if (!mine) await _drop(file);
      rethrow;
    }
    _file = file;
    _written = text;
    _look(await file.stat());
    if (!_closed) fileName!.value = p.basename(file.path);
  }

  static Future<void> _overwrite(File file, List<int> bytes) async {
    // This mode doesn't empty the file first.
    final open = await file.open(mode: FileMode.append);
    try {
      final had = await open.length();
      // What it grows by comes first: where the disk is full that fails, and
      // the old text is still whole.
      if (bytes.length > had) {
        try {
          await open.setPosition(had);
          await open.writeFrom(bytes, had);
          await open.flush();
        } on FileSystemException {
          await open.truncate(had);
          rethrow;
        }
      }
      await open.setPosition(0);
      await open.writeFrom(bytes, 0, math.min(had, bytes.length));
      await open.truncate(bytes.length);
      await open.flush();
    } finally {
      await open.close();
    }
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
    return _free(_store.path, name, '.txt');
  }

  static Future<File> _free(String folder, String name, String ending) async {
    for (var number = 1; ; number++) {
      final file = File(
        p.join(folder, number == 1 ? '$name$ending' : '$name $number$ending'),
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
        when fileName == null &&
            _now.trim().isEmpty &&
            _written == _now &&
            await _isMine()) {
      await _drop(file);
    }
    _unwatch();
    unawaited(_elsewhere.close());
    _kept.dispose();
    fileName?.dispose();
  }
}
