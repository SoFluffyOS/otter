import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/services/text_edit.dart';

void main() {
  TextEdit edit(String a, int ac, String b, int bc) =>
      textEdit((text: a, cursor: ac), (text: b, cursor: bc));

  test('typing at the end inserts there', () {
    expect(edit('hel', 3, 'hello', 5), (
      before: '',
      after: '',
      insert: 'lo',
      move: 0,
    ));
  });

  test('backspace deletes before the cursor', () {
    expect(edit('help', 4, 'hel', 3), (
      before: 'p',
      after: '',
      insert: '',
      move: 0,
    ));
  });

  test('forward delete deletes after the cursor', () {
    expect(edit('abc', 1, 'ac', 1), (
      before: '',
      after: 'b',
      insert: '',
      move: 0,
    ));
  });

  test('typing in the middle keeps the text after the cursor', () {
    expect(edit('ac', 1, 'abc', 2), (
      before: '',
      after: '',
      insert: 'b',
      move: 0,
    ));
  });

  test('a correction behind the cursor replaces up to the cursor', () {
    expect(edit('teh ', 4, 'the ', 4), (
      before: 'eh ',
      after: '',
      insert: 'he ',
      move: 0,
    ));
  });

  test('a cursor that moves without a change moves by characters', () {
    expect(edit('a😀c', 4, 'a😀c', 1), (
      before: '',
      after: '',
      insert: '',
      move: -2,
    ));
  });

  test('characters outside the basic plane stay whole', () {
    expect(edit('a😀', 3, 'a', 1).before, '😀');
    expect(edit('😀', 2, '😃', 2), (
      before: '😀',
      after: '',
      insert: '😃',
      move: 0,
    ));
  });

  test('byte offsets become UTF-16 offsets', () {
    expect(utf16Offset('é!', 2), 1);
    expect(utf16Offset('😀x', 4), 2);
    expect(utf16Offset('ab', 9), 2);
  });
}
