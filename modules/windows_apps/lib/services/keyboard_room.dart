import 'dart:async';

import 'package:flutter/widgets.dart';

/// Whether the on-screen keyboard covers part of a screen.
bool get onScreenKeyboardUp => WidgetsBinding.instance.platformDispatcher.views
    .any((view) => view.viewInsets.bottom > 0);

/// Keeps a program's window as high as it was while the on-screen keyboard
/// makes its Otter window lower.
///
/// Each change of size has the program lay itself out and draw again, and
/// some don't get over it: Steam's window stays blank. The view slides the
/// picture instead, so that the text cursor stays in sight.
class KeyboardRoom with WidgetsBindingObserver {
  KeyboardRoom(this._resize);

  final void Function(int width, int height) _resize;

  /// The size the program has, in the screen's pixels.
  (int, int)? get size => _size;
  (int, int)? _size;

  /// The lower one that its Otter window has meanwhile.
  (int, int)? _held;

  Timer? _settle;

  /// How long the Otter window may take to get its height back once the
  /// keyboard is away.
  static const settling = Duration(milliseconds: 300);

  /// The size of the Otter window's inside, in the screen's pixels.
  void resize(int width, int height) {
    final size = _size;
    final lower = size != null && width == size.$1 && height < size.$2;
    if (lower && (_held != null || onScreenKeyboardUp)) {
      if (_held == null) WidgetsBinding.instance.addObserver(this);
      _held = (width, height);
      _look();
      return;
    }
    _letGo();
    _size = (width, height);
    _resize(width, height);
  }

  @override
  void didChangeMetrics() => _look();

  /// Without a keyboard, an Otter window that stays lower was made so.
  void _look() {
    _settle?.cancel();
    _settle = onScreenKeyboardUp
        ? null
        : Timer(settling, () {
            final (width, height) = _held!;
            _letGo();
            resize(width, height);
          });
  }

  void _letGo() {
    _settle?.cancel();
    _settle = null;
    if (_held == null) return;
    _held = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  void dispose() => _letGo();
}
