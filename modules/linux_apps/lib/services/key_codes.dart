/// Linux key codes (`linux/input-event-codes.h`) for USB HID keyboard
/// usages, as the kernel's HID driver maps them (`hid-input.c`).
const _hidToLinux = <int, int>{
  // Letters A to Z.
  0x04: 30, 0x05: 48, 0x06: 46, 0x07: 32, 0x08: 18, 0x09: 33, 0x0a: 34,
  0x0b: 35, 0x0c: 23, 0x0d: 36, 0x0e: 37, 0x0f: 38, 0x10: 50, 0x11: 49,
  0x12: 24, 0x13: 25, 0x14: 16, 0x15: 19, 0x16: 31, 0x17: 20, 0x18: 22,
  0x19: 47, 0x1a: 17, 0x1b: 45, 0x1c: 21, 0x1d: 44,
  // Digits 1 to 0.
  0x1e: 2, 0x1f: 3, 0x20: 4, 0x21: 5, 0x22: 6, 0x23: 7, 0x24: 8, 0x25: 9,
  0x26: 10, 0x27: 11,
  // Enter, Escape, Backspace, Tab, Space, and the punctuation keys.
  0x28: 28, 0x29: 1, 0x2a: 14, 0x2b: 15, 0x2c: 57, 0x2d: 12, 0x2e: 13,
  0x2f: 26, 0x30: 27, 0x31: 43, 0x32: 43, 0x33: 39, 0x34: 40, 0x35: 41,
  0x36: 51, 0x37: 52, 0x38: 53, 0x39: 58,
  // F1 to F12.
  0x3a: 59, 0x3b: 60, 0x3c: 61, 0x3d: 62, 0x3e: 63, 0x3f: 64, 0x40: 65,
  0x41: 66, 0x42: 67, 0x43: 68, 0x44: 87, 0x45: 88,
  // Print Screen, Scroll Lock, Pause, Insert, Home, Page Up, Delete, End,
  // Page Down, and the arrows.
  0x46: 99, 0x47: 70, 0x48: 119, 0x49: 110, 0x4a: 102, 0x4b: 104,
  0x4c: 111, 0x4d: 107, 0x4e: 109, 0x4f: 106, 0x50: 105, 0x51: 108,
  0x52: 103,
  // The number pad.
  0x53: 69, 0x54: 98, 0x55: 55, 0x56: 74, 0x57: 78, 0x58: 96, 0x59: 79,
  0x5a: 80, 0x5b: 81, 0x5c: 75, 0x5d: 76, 0x5e: 77, 0x5f: 71, 0x60: 72,
  0x61: 73, 0x62: 82, 0x63: 83,
  // The key beside left Shift on ISO keyboards, Menu, Power, keypad =.
  0x64: 86, 0x65: 127, 0x66: 116, 0x67: 117,
  // Control, Shift, Alt and Super, left then right.
  0xe0: 29, 0xe1: 42, 0xe2: 56, 0xe3: 125, 0xe4: 97, 0xe5: 54, 0xe6: 100,
  0xe7: 126,
};

/// The Linux key code for a USB HID usage such as Flutter's
/// `PhysicalKeyboardKey.usbHidUsage` (page 7, the keyboard), or null for
/// a key Linux programs wouldn't know.
int? linuxKeyCode(int usbHidUsage) {
  if (usbHidUsage >> 16 != 0x07) {
    return null;
  }
  return _hidToLinux[usbHidUsage & 0xffff];
}

/// Linux's code for the left mouse button; right and middle follow.
const linuxLeftButton = 0x110, linuxRightButton = 0x111;

/// Linux's code for the middle mouse button.
const linuxMiddleButton = 0x112;

/// The ones at a mouse's side, for back and forward.
const linuxSideButton = 0x113, linuxExtraButton = 0x114;

/// Linux's code for the left Shift key.
const linuxLeftShift = 42;

/// Ctrl and V, which paste.
const linuxLeftControl = 29, linuxV = 47;

/// The key, and whether Shift is down, that types [character] in Otter's
/// layout: a US keyboard, and more letters on keys it doesn't have. Null
/// for a character without a key.
({int code, bool shift})? linuxKeyFor(int character) {
  final char = String.fromCharCode(character);
  if (_usKeys[char] case final code?) return (code: code, shift: false);
  if (_usKeys[char.toLowerCase()] case final code?
      when char != char.toLowerCase()) {
    return (code: code, shift: true);
  }
  if (_usShifted[char] case final code?) return (code: code, shift: true);
  return _moreByCharacter[char];
}

/// The letters and marks a US keyboard lacks, each pair on a key that no
/// keyboard sends through Otter: without Shift, then with it. The keymap
/// `assets/keymaps/us.xkb` has the same, and `keymap_test.dart` compares
/// them. X11 has no codes above 255, eight more than Linux's, and every
/// program gets this one keymap, so there is room for these and no more.
const moreLinuxKeys = <int, String>{
  130: 'àÀ',
  132: 'ảẢ',
  139: 'ãÃ',
  140: 'áÁ',
  141: 'ạẠ',
  144: 'ăĂ',
  145: 'ằẰ',
  146: 'ẳẲ',
  147: 'ẵẴ',
  148: 'ắẮ',
  149: 'ặẶ',
  151: 'âÂ',
  153: 'ầẦ',
  154: 'ẩẨ',
  157: 'ẫẪ',
  160: 'ấẤ',
  169: 'ậẬ',
  170: 'èÈ',
  171: 'ẻẺ',
  175: 'ẽẼ',
  176: 'éÉ',
  177: 'ẹẸ',
  178: 'êÊ',
  179: 'ềỀ',
  180: 'ểỂ',
  183: 'ễỄ',
  184: 'ếẾ',
  185: 'ệỆ',
  186: 'ìÌ',
  187: 'ỉỈ',
  188: 'ĩĨ',
  189: 'íÍ',
  190: 'ịỊ',
  191: 'òÒ',
  192: 'ỏỎ',
  193: 'õÕ',
  194: 'óÓ',
  202: 'ọỌ',
  203: 'ôÔ',
  204: 'ồỒ',
  209: 'ổỔ',
  211: 'ỗỖ',
  212: 'ốỐ',
  213: 'ộỘ',
  214: 'ơƠ',
  215: 'ờỜ',
  216: 'ởỞ',
  218: 'ỡỠ',
  219: 'ớỚ',
  220: 'ợỢ',
  221: 'ùÙ',
  222: 'ủỦ',
  226: 'ũŨ',
  227: 'úÚ',
  228: 'ụỤ',
  229: 'ưƯ',
  230: 'ừỪ',
  231: 'ửỬ',
  232: 'ữỮ',
  233: 'ứỨ',
  235: 'ựỰ',
  236: 'ỳỲ',
  237: 'ỷỶ',
  238: 'ỹỸ',
  239: 'ýÝ',
  240: 'ỵỴ',
  241: 'đĐ',
  242: 'äÄ',
  243: 'öÖ',
  244: 'üÜ',
  245: 'ñÑ',
  246: 'çÇ',
  247: 'åÅ',
  128: 'øØ',
  129: 'æÆ',
  134: 'ëË',
  143: 'îÎ',
  150: 'ïÏ',
  155: 'ûÛ',
  156: 'ßẞ',
  217: '€£',
  224: '‘’',
  225: '“”',
  234: '–—',
};

final _moreByCharacter = {
  for (final MapEntry(key: code, value: pair) in moreLinuxKeys.entries)
    for (final (i, character) in pair.split('').indexed)
      character: (code: code, shift: i == 1),
};

const _usKeys = <String, int>{
  'a': 30,
  'b': 48,
  'c': 46,
  'd': 32,
  'e': 18,
  'f': 33,
  'g': 34,
  'h': 35,
  'i': 23,
  'j': 36,
  'k': 37,
  'l': 38,
  'm': 50,
  'n': 49,
  'o': 24,
  'p': 25,
  'q': 16,
  'r': 19,
  's': 31,
  't': 20,
  'u': 22,
  'v': 47,
  'w': 17,
  'x': 45,
  'y': 21,
  'z': 44,
  '1': 2,
  '2': 3,
  '3': 4,
  '4': 5,
  '5': 6,
  '6': 7,
  '7': 8,
  '8': 9,
  '9': 10,
  '0': 11,
  ' ': 57,
  '\n': 28,
  '\t': 15,
  '-': 12,
  '=': 13,
  '[': 26,
  ']': 27,
  '\\': 43,
  ';': 39,
  "'": 40,
  '`': 41,
  ',': 51,
  '.': 52,
  '/': 53,
};

const _usShifted = <String, int>{
  '!': 2,
  '@': 3,
  '#': 4,
  r'$': 5,
  '%': 6,
  '^': 7,
  '&': 8,
  '*': 9,
  '(': 10,
  ')': 11,
  '_': 12,
  '+': 13,
  '{': 26,
  '}': 27,
  '|': 43,
  ':': 39,
  '"': 40,
  '~': 41,
  '<': 51,
  '>': 52,
  '?': 53,
};
