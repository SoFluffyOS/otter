import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/shell_quote.dart';

void main() {
  test('a path is typed as it is where a shell takes it so', () {
    expect(quotePath('/root/Shared/a-b_1.txt'), '/root/Shared/a-b_1.txt');
    expect(quotePath('/a b'), "'/a b'");
    expect(quotePath("/it's"), r"'/it'\''s'");
  });

  test('a line break in a name is never typed as one', () {
    expect(quotePath("/a\nrm 'b"), r"$'/a\012rm \'b'");
  });

  test('the shell of Windows gets double quotes', () {
    expect(quotePath(r'C:\Users\a.txt', cmd: true), r'C:\Users\a.txt');
    expect(quotePath(r'C:\My files\a', cmd: true), r'"C:\My files\a"');
  });

  test('a shell reads each back whole', () async {
    const paths = [
      '/a b',
      "/it's",
      r'/$HOME/`id`/"x"',
      '/*?[a]',
      r'/back\slash',
      '/tiếng Việt',
      '/a\nb\t1\x1b\'c\\d',
      '/~;&|<>()#!',
    ];
    final result = await Process.run('/bin/bash', [
      '-c',
      "printf '%s\\0' ${paths.map(quotePath).join(' ')}",
    ]);
    expect('${result.stdout}'.split('\x00')..removeLast(), paths);
  }, skip: Platform.isWindows ? 'There is no bash' : false);
}
