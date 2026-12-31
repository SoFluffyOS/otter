import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/services/windows_image.dart';

/// A piece of the image isn't what Microsoft made, however often it's asked
/// for.
class WrongPiece implements Exception {
  const WrongPiece(this.number);

  final int number;

  @override
  String toString() => 'piece $number';
}

/// Downloads the pieces of [image] that the unpacker asks for, a little ahead
/// of it, and checks each. They are files in [folder], which the unpacker
/// deletes once it's done with them.
class WindowsPieces {
  WindowsPieces(
    this.image,
    this.folder, {
    required this.sums,
    required this.source,
    required this.cancel,
    required this.onProgress,
    this.pieceSize = WindowsImage.pieceSize,
  });

  final WindowsImage image;
  final String folder;

  /// The SHA-256 of each piece, one after another.
  final Uint8List sums;
  final HttpSource source;
  final InstallCancel cancel;

  /// Hears of the bytes that are there and of all that it takes.
  final void Function(int done, int total) onProgress;
  final int pieceSize;

  /// So many come at once: a server far away takes a while to answer each.
  static const _atOnce = 4;

  /// So many may wait for the unpacker, half a gigabyte.
  static const _ahead = 128;

  /// How often a piece may come wrong.
  static const _tries = 3;

  /// What to download, in the order of the image.
  final _planned = Queue<int>();

  /// What the unpacker waits for.
  final _urgent = Queue<int>();
  final _coming = <int, Future<void>>{};

  /// What came and still has to be used.
  final _waiting = <int>{};

  /// What of the plan hasn't come yet, and how many there were at first.
  final _missing = <int>{};
  int _all = 0;

  void Function(int piece)? _tell;
  Future<void> _saved = Future.value();
  final _failed = Completer<Never>();
  bool _closed = false;

  int get _count => (image.size + pieceSize - 1) ~/ pieceSize;
  String _path(int piece) => '$folder/$piece';
  static String _doneIn(String folder) => '$folder/done';

  /// How much an install that was stopped had downloaded.
  static Future<int> doneIn(String folder) async {
    try {
      return int.parse(await File(_doneIn(folder)).readAsString());
    } on Exception {
      return 0;
    }
  }

  /// Whether everything the unpacker needs has come.
  bool get complete => _all > 0 && _missing.isEmpty;

  /// Fails when the pieces can't be had.
  Future<Never> get failed => _failed.future;

  /// Makes [folder] ready. Whether it has pieces of the same image.
  Future<bool> open() async {
    _failed.future.ignore();
    if (sums.length != _count * 32) {
      throw ArgumentError('${sums.length ~/ 32} hashes for $_count pieces');
    }
    final about = File('$folder/image');
    final text = '${image.size} $pieceSize ${image.sha256}\n';
    final same = await about.exists() && await about.readAsString() == text;
    if (!same) {
      await removeTree(folder);
      await Directory(folder).create(recursive: true);
      await about.writeAsString(text);
    }
    return same;
  }

  /// Tells the unpacker of each piece that comes through [tell], from now on.
  // ignore: use_setters_to_change_properties
  void attach(void Function(int piece) tell) => _tell = tell;

  /// Takes a line the unpacker printed. Whether it was about pieces.
  bool take(String line) {
    switch (line.split(' ')) {
      case ['need', final piece]:
        final number = int.parse(piece);
        if (!_coming.containsKey(number)) _urgent.add(number);
      case ['used', final piece]:
        _waiting.remove(int.parse(piece));
      case ['pieces', final all, ...final runs]:
        _all = int.parse(all);
        for (final run in runs) {
          final [first, last] = run.split('-');
          for (var i = int.parse(first); i <= int.parse(last); i++) {
            _planned.add(i);
            _missing.add(i);
          }
        }
        _progress();
      default:
        return false;
    }
    _fill();
    return true;
  }

  void _fill() {
    while (!_closed && _coming.length < _atOnce) {
      final int piece;
      if (_urgent.isNotEmpty) {
        piece = _urgent.removeFirst();
      } else if (_planned.isNotEmpty && _waiting.length < _ahead) {
        piece = _planned.removeFirst();
      } else {
        return;
      }
      if (_coming.containsKey(piece)) continue;
      _coming[piece] = _bring(piece).then(
        (_) {
          unawaited(_coming.remove(piece));
          if (_closed) return;
          if (_missing.remove(piece)) {
            _waiting.add(piece);
            _progress();
          }
          _tell?.call(piece);
          _fill();
        },
        onError: (Object error, StackTrace trace) {
          unawaited(_coming.remove(piece));
          if (!_failed.isCompleted) _failed.completeError(error, trace);
          _closed = true;
        },
      );
    }
  }

  void _progress() {
    // The last piece can be smaller, which nobody will notice.
    final done = (_all - _missing.length) * pieceSize;
    onProgress(done, _all * pieceSize);
    _saved = _saved.then((_) => File(_doneIn(folder)).writeAsString('$done'));
  }

  Future<void> _bring(int piece) async {
    final path = _path(piece);
    // It only gets this name once it's right.
    if (await File(path).exists()) return;
    if (piece < 0 || piece >= _count) throw WrongPiece(piece);
    final from = piece * pieceSize;
    final sum = Uint8List.sublistView(sums, piece * 32, piece * 32 + 32);
    for (var tries = 1; ; tries++) {
      final bytes = await source.part(
        image.url,
        from: from,
        length: min(pieceSize, image.size - from),
        size: image.size,
        cancel: cancel,
      );
      if (await _keep(bytes, Uint8List.fromList(sum), path)) return;
      if (tries >= _tries) throw WrongPiece(piece);
    }
  }

  /// Writes [bytes] to [path] if [sum] is theirs, beside the interface.
  static Future<bool> _keep(Uint8List bytes, Uint8List sum, String path) =>
      Isolate.run(() {
        final found = sha256.convert(bytes).bytes;
        for (var i = 0; i < sum.length; i++) {
          if (found[i] != sum[i]) return false;
        }
        File('$path.new')
          ..writeAsBytesSync(bytes)
          ..renameSync(path);
        return true;
      });

  /// Stops, and waits until nothing is written any more.
  Future<void> close() async {
    _closed = true;
    _tell = null;
    source.close();
    await Future.wait(_coming.values.toList());
    await _saved;
  }
}
