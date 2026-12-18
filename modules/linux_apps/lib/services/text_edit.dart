import 'dart:convert';

/// A field's text with the cursor in it, in UTF-16 offsets.
typedef CursorText = ({String text, int cursor});

/// What turns one text into another at a program's cursor, in the terms
/// `zwp_text_input_v3` has: text to delete on either side of the cursor,
/// text to insert there, and how many characters the cursor then moves.
typedef TextEdit = ({String before, String after, String insert, int move});

/// The edit that turns [old] into [now], touching as little as it can
/// around the old cursor. A change away from the cursor is taken as one
/// that reaches it, since a program edits only at its cursor.
TextEdit textEdit(CursorText old, CursorText now) {
  final a = old.text, b = now.text;
  final cursor = old.cursor.clamp(0, a.length);
  var prefix = 0;
  final shorter = a.length < b.length ? a.length : b.length;
  while (prefix < shorter && a.codeUnitAt(prefix) == b.codeUnitAt(prefix)) {
    prefix++;
  }
  if (prefix > cursor) prefix = cursor;
  var suffix = 0;
  while (suffix < shorter - prefix &&
      a.codeUnitAt(a.length - 1 - suffix) ==
          b.codeUnitAt(b.length - 1 - suffix)) {
    suffix++;
  }
  if (suffix > a.length - cursor) suffix = a.length - cursor;
  // Never between the halves of a character outside the basic plane.
  if (prefix > 0 && _high(a.codeUnitAt(prefix - 1))) prefix--;
  if (suffix > 0 && _low(a.codeUnitAt(a.length - suffix))) suffix--;
  final insert = b.substring(prefix, b.length - suffix);
  final landed = prefix + insert.length;
  final target = now.cursor.clamp(0, b.length);
  return (
    before: a.substring(prefix, cursor),
    after: a.substring(cursor, a.length - suffix),
    insert: insert,
    move: target >= landed
        ? b.substring(landed, target).runes.length
        : -b.substring(target, landed).runes.length,
  );
}

bool _high(int unit) => unit >= 0xd800 && unit < 0xdc00;
bool _low(int unit) => unit >= 0xdc00 && unit < 0xe000;

/// The UTF-16 offset of byte [offset] of [text] in UTF-8.
int utf16Offset(String text, int offset) {
  final bytes = utf8.encode(text);
  if (offset <= 0) return 0;
  if (offset >= bytes.length) return text.length;
  return utf8.decode(bytes.sublist(0, offset), allowMalformed: true).length;
}
