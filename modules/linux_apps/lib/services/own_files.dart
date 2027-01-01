import 'dart:convert';
import 'dart:io';

/// The line by which Otter knows its own files in Debian: a person's own
/// stay.
const ownFileMark = '# Written by Otter, which replaces it.';

/// Writes [text], which has the [ownFileMark], at [path] in the Linux root
/// folder [root]. False when it's there already, or the person has a file of
/// their own there.
bool writeOwnFile(String root, String path, String text) {
  final file = File('$root/$path');
  if (file.existsSync()) {
    final now = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
    if (now == text || !now.contains(ownFileMark)) return false;
  }
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(text);
  return true;
}
