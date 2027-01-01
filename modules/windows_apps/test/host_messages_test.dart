import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/key_codes.dart';
import 'package:otter_windows_apps/services/program_list.dart';

void main() {
  test('reads what the engine says about a window', () {
    final window = parseHostMessage('l 65794 1\tC:\\a b\\x.exe\tTitle\twith');
    expect(window, isA<HostWindow>());
    window as HostWindow;
    expect(window.id, 65794);
    expect(window.minimized, isTrue);
    expect(window.program, r'C:\a b\x.exe');
    expect(window.title, 'Title\twith');

    expect((parseHostMessage('- 7')! as HostWindowEnded).id, 7);
    expect(parseHostMessage('e'), isA<HostGone>());
    expect(parseHostMessage('m'), isA<HostMinimized>());
    // Not the same as a bare one: a game holds the mouse.
    expect((parseHostMessage('m 1')! as HostMouseHeld).held, isTrue);
    expect((parseHostMessage('m 0')! as HostMouseHeld).held, isFalse);
    expect(
      (parseHostMessage('i 3 4 1 16 0 0 200 200')! as HostCaret).caret,
      const Rect.fromLTWH(3, 4, 1, 16),
    );
    expect((parseHostMessage('i 0 0 0 0 0 0 0 0')! as HostCaret).caret, isNull);
    expect((parseHostMessage('g 2 5 6')! as HostTouch).drags, isTrue);
    final bar = parseHostMessage('b 1 640 480 300')! as HostTitleBar;
    expect(bar.bar, WindowsTitleBar.windows);
    expect((bar.width, bar.height, bar.scale), (640, 480, 3));
    expect((bar.leastWidth, bar.leastHeight), (0, 0));
    final sizes = parseHostMessage('b 2 0 0 100 900 600')! as HostTitleBar;
    expect((sizes.leastWidth, sizes.leastHeight), (900, 600));
    final wish = parseHostMessage('r 2')! as HostWish;
    expect(wish.wish, WindowsWish.maximize);
  });

  test('reads which file a program lacks', () {
    final missing = parseHostMessage('s missing MSVCP140.dll\tLumide.exe');
    expect(missing, isA<HostMissing>());
    missing as HostMissing;
    expect(missing.file, 'MSVCP140.dll');
    expect(missing.program, 'Lumide.exe');
    expect(parseHostMessage('s missing x.dll'), isNull);
  });

  test('reads what Windows leaves to the phone', () {
    final page = parseHostMessage('s open https://example.com/a b');
    expect((page! as HostOpen).what, 'https://example.com/a b');
    expect(parseHostMessage('s open '), isNull);
    // Otter has no use for these.
    expect(parseHostMessage('s share /phone/a.txt'), isNull);
    expect(parseHostMessage('s menu '), isNull);
  });

  test('a line it can\'t read is left out', () {
    for (final line in [
      '',
      'f 0 0 0 0',
      'f 9 9 8 0',
      'd 1 2',
      'b 3 0 0 100',
      'b 1 640 480 50',
      'b 1 640 480',
      'r 7',
      'l x',
      'o 1 2 z',
    ]) {
      expect(parseHostMessage(line), isNull, reason: line);
    }
  });

  test('clipboard text keeps its lines and backslashes', () {
    const text = 'C:\\new\nline\\n';
    expect(unescapeText(escapeText(text)), text);
    expect(escapeText(text).contains('\n'), isFalse);
    expect(escapeText('a\r\nb'), r'a\nb');
  });

  test('icons come alpha first and are kept blue first', () {
    final message = parseHostMessage('o 9 1 80112233')! as HostIcon;
    expect(message.id, 9);
    expect(message.icon.pixels, [0x33, 0x22, 0x11, 0x80]);
  });

  test('reads the list of programs', () {
    final programs = parsePrograms(
      '1\n'
      'C:\\p\\Paint.lnk\tC:\\Windows\\System32\\MSPaint.exe\tPaint\t1 ff000000\t2\n'
      'C:\\p\\Bare.exe\tC:\\p\\Bare.exe\tBare\t0 \t0\n'
      'cut off\n',
    );
    expect([for (final p in programs) p.name], ['Paint', 'Bare']);
    expect(programs.first.file, 'mspaint.exe');
    expect(programs.first.icon!.size, 1);
    expect(programs.last.icon, isNull);
    expect(parsePrograms('2\na\tb\tc\t0 '), isEmpty);
    expect(parsePrograms(''), isEmpty);
  });

  test('keys have Windows\' codes', () {
    int? code(int usage) => windowsKeyCode(0x070000 | usage);
    expect(code(0x04), 0x41);
    expect(code(0x1d), 0x5a);
    expect(code(0x27), 0x30);
    expect(code(0x45), 0x7b);
    expect(code(0x61), 0x69);
    expect(code(0x62), 0x60);
    expect(code(0x28), windowsEnter);
    expect(windowsKeyCode(0x0c0001), isNull);
  });
}
