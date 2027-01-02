import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A kept note, as a list shows it.
class NoteInfo {
  const NoteInfo(this.id, this.title);

  /// What [NoteStore.open] takes: the path of its file.
  final String id;

  /// The name of its file, which follows the note's first line.
  final String title;
}

/// Keeps notes, each as a text file that Files shows too.
abstract interface class NoteStore {
  /// The folder they are in, as Files calls it.
  String get folder;

  /// The notes, the last changed first.
  List<NoteInfo> recent();

  /// Whether the file at [path] is a note.
  bool isNote(String path);

  /// Opens the note [id], or any other text file by its path. Null when it's
  /// gone or isn't text Notes can keep as it is.
  Future<KeptNote?> open(String id);

  /// A new note, which has a file once something is written.
  KeptNote create();
}

/// One open note.
abstract interface class KeptNote {
  /// What tells it from others. It changes with the note's name, and is
  /// null before it has a file.
  String? get id;

  /// The name of its file for one that isn't a note, as a list in Documents:
  /// that keeps its name whatever its first line says. Null for a note.
  ValueListenable<String>? get fileName;

  /// Its text when it was opened.
  String get text;

  /// Whether what was typed is kept, or will be in a moment. False while
  /// that fails.
  ValueListenable<bool> get kept;

  /// What another program wrote in the file while nothing typed here waited
  /// to be written: this is its text now.
  Stream<String> get elsewhere;

  /// Keeps [text] from now on.
  void change(String text);

  /// Writes what isn't written yet. Whether all of it is kept.
  Future<bool> flush();

  /// Writes what isn't written yet and lets go of it. An empty note leaves
  /// no file.
  Future<void> close();
}

/// What the file of a note with [text] is called, from its first line, or
/// null for a note without text. Every system Otter runs on takes the name,
/// memory cards included.
String? noteName(String text) {
  final heading = text
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  if (heading.isEmpty) return null;
  var name = heading
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f\x7f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      // A dot in front would hide it, and Windows drops one at the end.
      .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
  // A name may have 255 bytes at most. Whole letters only, emoji included.
  final short = StringBuffer();
  var bytes = 0;
  for (final letter in name.characters.take(60)) {
    bytes += letter.runes.fold(0, (sum, rune) => sum + _bytes(rune));
    if (bytes > 180) break;
    short.write(letter);
  }
  name = short.toString().replaceAll(RegExp(r'[. ]+$'), '');
  if (name.isEmpty || _reserved.hasMatch(name)) return 'Note $name'.trim();
  return name;
}

int _bytes(int rune) => switch (rune) {
  < 0x80 => 1,
  < 0x800 => 2,
  < 0x10000 => 3,
  _ => 4,
};

/// Names that Windows keeps for devices.
final _reserved = RegExp(
  r'^(con|prn|aux|nul|com\d|lpt\d)(\..*)?$',
  caseSensitive: false,
);
