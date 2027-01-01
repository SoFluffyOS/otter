import 'package:flutter/foundation.dart';

/// Where a program started from the launcher shows: its window, a [W], once
/// it opens one, and what is happening until then.
class ProgramSlot<W extends Object> extends ChangeNotifier {
  ProgramSlot(this.name, {this._window});

  /// The program's name, in the language on screen.
  final String Function() name;

  /// The program's window, once it opened one.
  W? get window => _window;
  W? _window;
  set window(W? value) {
    _window = value;
    notifyListeners();
  }

  /// Whether the program said it won't run here as it is, which a setting
  /// can change. Set before [ended].
  bool refused = false;

  /// Whether the program ended, or seems to have, without a window.
  bool get ended => _ended;
  bool _ended = false;
  set ended(bool value) {
    if (value == _ended) return;
    _ended = value;
    notifyListeners();
  }
}
