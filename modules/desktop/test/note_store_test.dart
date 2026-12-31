import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';

void main() {
  test('a note is named after its first line, as every system takes it', () {
    for (final (text, name) in [
      ('Milk\nEggs', 'Milk'),
      ('\n   \n  Second line ', 'Second line'),
      ('Trip: 12/5 "Huế"?', 'Trip 12 5 Huế'),
      ('.hidden...', 'hidden'),
      ('a\tb', 'a b'),
      ('', null),
      (' \n\t', null),
      ('???', 'Note'),
      ('con', 'Note con'),
      ('LPT1.txt', 'Note LPT1.txt'),
      ('Console', 'Console'),
    ]) {
      expect(noteName(text), name, reason: jsonEncode(text));
    }
    expect(noteName('x' * 300), 'x' * 60);
    final family = noteName('👨‍👩‍👧‍👦' * 60)!;
    expect(utf8.encode(family).length, lessThanOrEqualTo(180));
    expect('👨‍👩‍👧‍👦' * 60, startsWith(family));
    expect(family, endsWith('👦'), reason: 'no letter is cut in half');
  });
}
