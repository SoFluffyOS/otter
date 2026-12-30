import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:xterm2/xterm.dart';

/// The Terminal's colors: text, cursor and selection from the desktop's
/// palette, and the sixteen a program picks by number, chosen to read on
/// the palette's light and dark windows.
TerminalTheme terminalTheme(DesktopPalette palette) {
  final dark = palette.isDark;
  Color pick(int onDark, int onLight) => Color(dark ? onDark : onLight);
  return TerminalTheme(
    cursor: palette.primary,
    selection: palette.primary.withValues(alpha: dark ? .4 : .3),
    foreground: palette.onSurface,
    background: palette.surface,
    black: pick(0xff000000, 0xff383a42),
    red: pick(0xffe06c75, 0xffe45649),
    green: pick(0xff98c379, 0xff50a14f),
    yellow: pick(0xffe5c07b, 0xffc18401),
    blue: pick(0xff61afef, 0xff4078f2),
    magenta: pick(0xffc678dd, 0xffa626a4),
    cyan: pick(0xff56b6c2, 0xff0184bc),
    white: pick(0xffabb2bf, 0xffa0a1a7),
    brightBlack: pick(0xff7f8693, 0xff696c77),
    brightRed: pick(0xfff0868e, 0xffca3b30),
    brightGreen: pick(0xffb1d696, 0xff3c8a3b),
    brightYellow: pick(0xfff2d39b, 0xff9c6a00),
    brightBlue: pick(0xff84c3f7, 0xff2a5fd4),
    brightMagenta: pick(0xffd89aea, 0xff8c1c8a),
    brightCyan: pick(0xff7accd6, 0xff016a98),
    brightWhite: pick(0xffffffff, 0xff202227),
    searchHitBackground: pick(0xffffff2b, 0xffffff00),
    searchHitBackgroundCurrent: palette.primary,
    searchHitForeground: const Color(0xff000000),
  );
}
