import 'dart:ui' show Offset;

import 'package:otter_android_apps/services/android_link.dart';

/// Every finger on an app, whoever puts it there: a hand on the screen, a
/// mouse, or a key of the game controls. Android hears of them together.
class AppFingers {
  AppFingers(this._link, this._display);

  final AndroidLink _link;
  final int? Function() _display;

  /// The fingers that are down, in the order they came.
  final _fingers = <({int owner, int id, Offset at})>[];

  bool get isEmpty => _fingers.isEmpty;

  int _indexOf(int owner) => _fingers.indexWhere((f) => f.owner == owner);

  /// [owner] puts a finger at [at], in the app's own pixels.
  void down(int owner, Offset at, {bool mouse = false}) {
    if (_indexOf(owner) >= 0) return;
    var id = 0;
    while (_fingers.any((f) => f.id == id)) {
      id++;
    }
    _fingers.add((owner: owner, id: id, at: at));
    _tell(
      _fingers.length == 1 ? TouchAction.down : TouchAction.pointerDown,
      _fingers.length - 1,
      mouse,
    );
  }

  void move(int owner, Offset at, {bool mouse = false}) {
    final index = _indexOf(owner);
    if (index < 0) return;
    _fingers[index] = (owner: owner, id: _fingers[index].id, at: at);
    _tell(TouchAction.move, 0, mouse);
  }

  void up(int owner, {bool mouse = false}) {
    final index = _indexOf(owner);
    if (index < 0) return;
    // Android counts the finger that goes as still there.
    _tell(
      _fingers.length == 1 ? TouchAction.up : TouchAction.pointerUp,
      index,
      mouse,
    );
    _fingers.removeAt(index);
  }

  /// What [owner] did counts for nothing. Android can only take back all
  /// fingers at once, so beside others this one just lifts.
  void cancel(int owner, {bool mouse = false}) {
    if (_indexOf(owner) < 0) return;
    if (_fingers.length > 1) return up(owner, mouse: mouse);
    _tell(TouchAction.cancel, 0, mouse);
    _fingers.clear();
  }

  void _tell(TouchAction action, int index, bool mouse) {
    final display = _display();
    if (display == null) return;
    _link.touch(
      display,
      action,
      index: index,
      fingers: [for (final (owner: _, :id, :at) in _fingers) (id: id, at: at)],
      mouse: mouse,
    );
  }
}
