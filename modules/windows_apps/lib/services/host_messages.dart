import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

/// Something the engine says over a link, one line of text each. The
/// engine's `host.cpp` describes them all; these are the ones Otter uses.
sealed class HostMessage {
  const HostMessage();
}

/// A new picture, in shared memory that comes with the line.
class HostFrame extends HostMessage {
  const HostFrame(this.width, this.height, this.stride, this.offset);

  final int width, height;

  /// Bytes from one row to the next, and before the first.
  final int stride, offset;
}

/// A part of the picture changed. It stays as it is until Otter answers.
class HostDamage extends HostMessage {
  const HostDamage(this.x, this.y, this.width, this.height);

  final int x, y, width, height;
}

/// Where text goes, in the picture's pixels, or null for nowhere.
class HostCaret extends HostMessage {
  const HostCaret(this.caret);

  final Rect? caret;
}

/// Whether a game has taken hold of the mouse: it hides the pointer and turns
/// its view with each movement.
class HostMouseHeld extends HostMessage {
  const HostMouseHeld({required this.held});

  final bool held;
}

/// What a finger that moves from [x], [y] does there.
class HostTouch extends HostMessage {
  const HostTouch(this.x, this.y, {required this.drags});

  final int x, y;

  /// Takes hold of what is there, rather than scrolling it.
  final bool drags;
}

/// The pointer's shape, one of Windows' `IDC_` numbers, or 0 for none.
class HostPointer extends HostMessage {
  const HostPointer(this.shape);

  final int shape;
}

/// The window this link shows is gone.
class HostGone extends HostMessage {
  const HostGone();
}

/// The window this link shows was minimized.
class HostMinimized extends HostMessage {
  const HostMinimized();
}

/// Who draws a window's title bar.
enum WindowsTitleBar {
  /// Nobody: it has none.
  none,

  /// Windows. The window's picture leaves it out, for Otter's.
  windows,

  /// The program itself, with its tabs or menu in it.
  own,
}

/// The window this link shows has such a [bar], and just one size, that of
/// [width] and [height], or any size from [leastWidth] and [leastHeight] up
/// if they are 0. It's meant to be shown [scale] times as large.
class HostTitleBar extends HostMessage {
  const HostTitleBar(
    this.bar,
    this.width,
    this.height,
    this.scale, {
    this.leastWidth = 0,
    this.leastHeight = 0,
  });

  final WindowsTitleBar bar;
  final int width, height, leastWidth, leastHeight;
  final double scale;
}

/// What a program's own title bar asks for its window.
enum WindowsWish {
  /// To go along with the pointer that is down.
  move,

  /// To be maximized, or no more if it is.
  maximize,
}

/// The program's own title bar was used.
class HostWish extends HostMessage {
  const HostWish(this.wish);

  final WindowsWish wish;
}

/// A window is there, or has another title or state.
class HostWindow extends HostMessage {
  const HostWindow(
    this.id, {
    required this.minimized,
    required this.program,
    required this.title,
  });

  final int id;
  final bool minimized;

  /// The path of the program it belongs to, as Windows writes it.
  final String program;
  final String title;
}

/// A window was closed.
class HostWindowEnded extends HostMessage {
  const HostWindowEnded(this.id);

  final int id;
}

/// A window's icon.
class HostIcon extends HostMessage {
  const HostIcon(this.id, this.icon);

  final int id;
  final WindowsIcon icon;
}

/// Windows' shell is there.
class HostShell extends HostMessage {
  const HostShell();
}

/// A program can't start: Windows has no [file] that it needs.
class HostMissing extends HostMessage {
  const HostMissing(this.file, this.program);

  final String file;

  /// The program's file name, as Windows writes it.
  final String program;
}

/// Windows leaves a web page, or a file on the device that none of its
/// programs opens, to whoever shows it.
class HostOpen extends HostMessage {
  const HostOpen(this.what);

  final String what;
}

/// Text was copied in Windows.
class HostClipboard extends HostMessage {
  const HostClipboard(this.text);

  final String text;
}

/// Windows was shut down.
class HostEnded extends HostMessage {
  const HostEnded();
}

/// A square picture, [size] pixels across.
class WindowsIcon {
  const WindowsIcon(this.size, this.pixels);

  final int size;

  /// Blue, green, red and alpha, a byte each.
  final Uint8List pixels;

  /// Reads [size] and eight digits a pixel, alpha first, as the engine
  /// writes them. Null when they don't fit together.
  static WindowsIcon? parse(int? size, String hex) {
    if (size == null || size <= 0 || size > 256) return null;
    if (hex.length != size * size * 8) return null;
    final pixels = Uint8List(size * size * 4);
    for (var i = 0; i < pixels.length; i++) {
      // Each pixel's bytes go the other way around in memory.
      final at = (i ~/ 4) * 8 + (3 - i % 4) * 2;
      final high = _digit(hex.codeUnitAt(at));
      final low = _digit(hex.codeUnitAt(at + 1));
      if (high < 0 || low < 0) return null;
      pixels[i] = high << 4 | low;
    }
    return WindowsIcon(size, pixels);
  }

  static int _digit(int unit) => switch (unit) {
    >= 0x30 && <= 0x39 => unit - 0x30,
    >= 0x61 && <= 0x66 => unit - 0x61 + 10,
    >= 0x41 && <= 0x46 => unit - 0x41 + 10,
    _ => -1,
  };
}

/// Reads one [line] from the engine, or returns null for one Otter has no
/// use for or can't read.
HostMessage? parseHostMessage(String line) {
  if (line == 'e') return const HostGone();
  if (line == 'm') return const HostMinimized();
  if (line.length < 3) return null;
  final rest = line.substring(2);
  switch (line[0]) {
    case 'f':
      if (_numbers(rest, 4) case [final w, final h, final stride, final at]
          when w > 0 && h > 0 && stride >= w * 4 && at >= 0) {
        return HostFrame(w, h, stride, at);
      }
    case 'd':
      if (_numbers(rest, 4) case [final x, final y, final w, final h]) {
        return HostDamage(x, y, w, h);
      }
    case 'i':
      if (_numbers(rest, 4) case [final x, final y, final w, final h]) {
        final none = x == 0 && y == 0 && w == 0 && h == 0;
        return HostCaret(
          none
              ? null
              : Rect.fromLTWH(
                  x.toDouble(),
                  y.toDouble(),
                  w.toDouble(),
                  h.toDouble(),
                ),
        );
      }
    case 'g':
      if (_numbers(rest, 3) case [final kind, final x, final y]) {
        return HostTouch(x, y, drags: kind == 2);
      }
    case 'b':
      if (_numbers(rest, 4) case [final bar, final w, final h, final percent]
          when bar >= 0 &&
              bar < WindowsTitleBar.values.length &&
              w >= 0 &&
              h >= 0 &&
              percent >= 100) {
        final least = _numbers(rest, 6);
        return HostTitleBar(
          WindowsTitleBar.values[bar],
          w,
          h,
          percent / 100,
          leastWidth: math.max(0, least?[4] ?? 0),
          leastHeight: math.max(0, least?[5] ?? 0),
        );
      }
    case 'r':
      return switch (rest) {
        '1' => const HostWish(WindowsWish.move),
        '2' => const HostWish(WindowsWish.maximize),
        _ => null,
      };
    case 'm':
      if (_numbers(rest, 1) case [final held]) {
        return HostMouseHeld(held: held != 0);
      }
    case 'q':
      if (_numbers(rest, 1) case [final shape]) return HostPointer(shape);
    case 'l':
      final parts = rest.split('\t');
      if (parts.length < 3) return null;
      if (_numbers(parts[0], 2) case [final id, final minimized]) {
        return HostWindow(
          id,
          minimized: minimized != 0,
          program: parts[1],
          title: parts.sublist(2).join('\t'),
        );
      }
    case '-':
      if (_numbers(rest, 1) case [final id]) return HostWindowEnded(id);
    case 'o':
      final parts = rest.split(' ');
      if (parts.length < 3) return null;
      final id = int.tryParse(parts[0]);
      final icon = WindowsIcon.parse(int.tryParse(parts[1]), parts[2]);
      if (id != null && icon != null) return HostIcon(id, icon);
    case 'h':
      return const HostShell();
    case 'p':
      return HostClipboard(unescapeText(rest));
    case 's':
      // What the engine asks of whoever shows it, by name.
      if (rest.startsWith('open ') && rest.length > 5) {
        return HostOpen(rest.substring(5));
      }
      if (!rest.startsWith('missing ')) return null;
      if (rest.substring(8).split('\t') case [final file, final program]
          when file.isNotEmpty && program.isNotEmpty) {
        return HostMissing(file, program);
      }
    case 'x':
      return const HostEnded();
  }
  return null;
}

/// The first [count] numbers of [text], or null when there are fewer.
List<int>? _numbers(String text, int count) {
  final parts = text.split(' ');
  if (parts.length < count) return null;
  final numbers = <int>[];
  for (final part in parts.take(count)) {
    final number = int.tryParse(part);
    if (number == null) return null;
    numbers.add(number);
  }
  return numbers;
}

/// [text] on one line, for the clipboard.
String escapeText(String text) =>
    text.replaceAll(r'\', r'\\').replaceAll('\r', '').replaceAll('\n', r'\n');

/// What [escapeText] made one line of.
String unescapeText(String line) => line.replaceAllMapped(
  RegExp(r'\\(.)'),
  (match) => match[1] == 'n' ? '\n' : match[1]!,
);
