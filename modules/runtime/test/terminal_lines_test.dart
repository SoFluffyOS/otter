import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/terminal_lines.dart';
import 'package:otter_runtime/view_models/terminal_view_model.dart';

Future<List<TerminalLine>> split(List<String> chunks) =>
    Stream.fromIterable(chunks).transform(const TerminalLines()).toList();

void main() {
  test('line feeds and carriage return pairs end lines', () async {
    expect(await split(['one\ntwo\r\nthree\n']), [
      (text: 'one', partial: false),
      (text: 'two', partial: false),
      (text: 'three', partial: false),
    ]);
  });

  test('a pair split between chunks is still one line end', () async {
    expect(await split(['two\r', '\nthree']), [
      (text: 'two', partial: false),
      (text: 'three', partial: false),
    ]);
  });

  test('a bare carriage return draws over the line, as curl does', () async {
    expect(await split(['\r  8%', '\r 52%\r100%\n', 'done\n']), [
      (text: '  8%', partial: true),
      (text: ' 52%', partial: true),
      (text: '100%', partial: false),
      (text: 'done', partial: false),
    ]);
  });

  test('unfinished text at the end still shows', () async {
    expect(await split(['last']), [(text: 'last', partial: false)]);
    expect(await split(['50%\r']), [(text: '50%', partial: false)]);
  });

  test('a progress meter takes one line in the Terminal', () {
    final entry = TerminalEntry('curl', '/root');
    RuntimeLine line(String text, {bool error = false, bool partial = false}) =>
        (text: text, error: error, partial: partial);
    entry
      ..add(line('Downloading'), limit: 10)
      ..add(line('  8%', error: true, partial: true), limit: 10)
      ..add(line('fetched index'), limit: 10)
      ..add(line(' 52%', error: true, partial: true), limit: 10)
      ..add(line('100%', error: true), limit: 10)
      ..add(line('next', error: true), limit: 10);
    expect(entry.lines.map((l) => l.text), [
      'Downloading',
      '100%',
      'fetched index',
      'next',
    ]);
    expect(entry.dropped, 0);
  });
}
