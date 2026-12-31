import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/services/key_codes.dart';

void main() {
  test('the keymap programs get types what Otter presses its keys for', () {
    final keymap = File('assets/keymaps/us.xkb').readAsStringSync();
    final codes = {
      for (final m in RegExp(
        r'^\s*<(\S+)>\s*=\s*(\d+);',
        multiLine: true,
      ).allMatches(keymap))
        // X counts from 8.
        m[1]!: int.parse(m[2]!) - 8,
    };
    String at(String hex) => String.fromCharCode(int.parse(hex, radix: 16));
    final typed = {
      for (final m in RegExp(
        r'key <(\S+)> \{ type= "\w+", symbols\[1\]= \[ U(\w+), U(\w+) \] \};',
      ).allMatches(keymap))
        codes[m[1]]!: at(m[2]!) + at(m[3]!),
    };
    expect(typed, moreLinuxKeys);
    expect(moreLinuxKeys.keys.every((c) => c + 8 <= 255), isTrue);
    for (final code in moreLinuxKeys.keys) {
      final name = codes.entries.firstWhere((e) => e.value == code).key;
      expect(
        RegExp('^\\s*key <$name>', multiLine: true).allMatches(keymap),
        hasLength(1),
        reason: 'key $code has one meaning',
      );
    }
  });

  test('every Vietnamese letter has a key, small and capital', () {
    const letters =
        'aàảãáạăằẳẵắặâầẩẫấậeèẻẽéẹêềểễếệiìỉĩíịoòỏõóọôồổỗốộ'
        'ơờởỡớợuùủũúụưừửữứựyỳỷỹýỵđ';
    for (final small in letters.split('')) {
      final key = linuxKeyFor(small.runes.single);
      expect(key?.shift, isFalse, reason: small);
      expect(linuxKeyFor(small.toUpperCase().runes.single), (
        code: key!.code,
        shift: true,
      ), reason: small);
    }
    expect(linuxKeyFor('漢'.runes.single), isNull);
  });

  test('no key a keyboard sends was taken for them', () {
    final sent = {
      for (var usage = 0; usage < 256; usage++) linuxKeyCode(0x70000 | usage),
    };
    expect(moreLinuxKeys.keys.where(sent.contains), isEmpty);
  });
}
