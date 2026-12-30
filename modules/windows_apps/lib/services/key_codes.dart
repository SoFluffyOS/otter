import 'package:flutter/services.dart';

/// Windows' key codes that Otter presses by itself.
const windowsBackspace = 0x08,
    windowsEnter = 0x0d,
    windowsControl = 0x11,
    windowsLeft = 0x25,
    windowsRight = 0x27,
    windowsDelete = 0x2e,
    windowsV = 0x56;

/// Windows' key codes (`VK_…`) for USB HID keyboard usages, beside the
/// letters, digits and runs of keys [windowsKeyCode] works out.
const _hidToWindows = <int, int>{
  // Enter, Escape, Backspace, Tab, Space.
  0x28: 0x0d, 0x29: 0x1b, 0x2a: 0x08, 0x2b: 0x09, 0x2c: 0x20,
  // Punctuation, where a US keyboard has it.
  0x2d: 0xbd, 0x2e: 0xbb, 0x2f: 0xdb, 0x30: 0xdd, 0x31: 0xdc, 0x32: 0xdc,
  0x33: 0xba, 0x34: 0xde, 0x35: 0xc0, 0x36: 0xbc, 0x37: 0xbe, 0x38: 0xbf,
  0x39: 0x14,
  // Print Screen, Scroll Lock, Pause, Insert, Home, Page Up, Delete, End,
  // Page Down, and the arrows.
  0x46: 0x2c, 0x47: 0x91, 0x48: 0x13, 0x49: 0x2d, 0x4a: 0x24, 0x4b: 0x21,
  0x4c: 0x2e, 0x4d: 0x23, 0x4e: 0x22, 0x4f: 0x27, 0x50: 0x25, 0x51: 0x28,
  0x52: 0x26,
  // The number pad.
  0x53: 0x90, 0x54: 0x6f, 0x55: 0x6a, 0x56: 0x6d, 0x57: 0x6b, 0x58: 0x0d,
  0x62: 0x60, 0x63: 0x6e,
  // The key beside left Shift on ISO keyboards, and Menu.
  0x64: 0xe2, 0x65: 0x5d,
  // Control, Shift, Alt and Windows, left then right. Right Alt types
  // characters on many keyboards, which go to Windows as such.
  0xe0: 0x11, 0xe1: 0x10, 0xe2: 0x12, 0xe3: 0x5b, 0xe4: 0x11, 0xe5: 0x10,
  0xe7: 0x5b,
};

/// Windows' key code for a USB HID usage such as Flutter's
/// `PhysicalKeyboardKey.usbHidUsage` (page 7, the keyboard), or null for a
/// key Windows gets no code for.
int? windowsKeyCode(int usbHidUsage) {
  if (usbHidUsage >> 16 != 0x07) return null;
  final usage = usbHidUsage & 0xffff;
  return switch (usage) {
    >= 0x04 && <= 0x1d => 0x41 + usage - 0x04, // A to Z
    >= 0x1e && <= 0x26 => 0x31 + usage - 0x1e, // 1 to 9
    0x27 => 0x30, // 0
    >= 0x3a && <= 0x45 => 0x70 + usage - 0x3a, // F1 to F12
    >= 0x59 && <= 0x61 => 0x61 + usage - 0x59, // 1 to 9 on the number pad
    _ => _hidToWindows[usage],
  };
}

/// Windows' key codes for keys an on-screen keyboard sends, which have no
/// place on a real one.
final _meanings = {
  LogicalKeyboardKey.backspace: windowsBackspace,
  LogicalKeyboardKey.tab: 0x09,
  LogicalKeyboardKey.enter: windowsEnter,
  LogicalKeyboardKey.numpadEnter: windowsEnter,
  LogicalKeyboardKey.escape: 0x1b,
  LogicalKeyboardKey.pageUp: 0x21,
  LogicalKeyboardKey.pageDown: 0x22,
  LogicalKeyboardKey.end: 0x23,
  LogicalKeyboardKey.home: 0x24,
  LogicalKeyboardKey.arrowLeft: windowsLeft,
  LogicalKeyboardKey.arrowUp: 0x26,
  LogicalKeyboardKey.arrowRight: windowsRight,
  LogicalKeyboardKey.arrowDown: 0x28,
  LogicalKeyboardKey.delete: windowsDelete,
  LogicalKeyboardKey.shiftLeft: 0x10,
  LogicalKeyboardKey.shiftRight: 0x10,
  LogicalKeyboardKey.controlLeft: windowsControl,
  LogicalKeyboardKey.controlRight: windowsControl,
  LogicalKeyboardKey.altLeft: 0x12,
};

/// Windows' key code for a key known by what it means: a named key, or a
/// letter or digit. Null for any other.
int? windowsKeyFor(LogicalKeyboardKey key) {
  if (_meanings[key] case final code?) return code;
  final label = key.keyLabel;
  if (label.length != 1) return null;
  final unit = label.toUpperCase().codeUnitAt(0);
  final plain = unit >= 0x30 && unit <= 0x39 || unit >= 0x41 && unit <= 0x5a;
  return plain ? unit : null;
}
