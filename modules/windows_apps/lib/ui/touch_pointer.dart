import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:otter_windows_apps/services/windows_window.dart';

/// A finger as Windows' mouse: a tap clicks, a finger held down clicks
/// with the right button, and one that moves scrolls or drags what is
/// under it, which Windows knows. In a game that holds the mouse it turns
/// the view.
class TouchPointer {
  TouchPointer(this.window, {this.onTap, this.onHold});

  final WindowsWindow window;
  final void Function()? onTap, onHold;

  /// How many of the screen's pixels a point has.
  double devicePixelRatio = 1;

  /// How many of the picture's pixels a point has.
  double get ratio => devicePixelRatio / window.scale;

  /// How many points a finger moves for each turn of the wheel by
  /// [_stepWheel], a twelfth of a notch, as in PocketNT.
  static const _step = 4.5;
  static const _stepWheel = 10;

  /// How often, and how many times, to look for Windows' answer about
  /// what is under the finger before scrolling.
  static const _look = Duration(milliseconds: 30);
  static const _looks = 6;

  int? _finger;
  _Doing _doing = _Doing.nothing;
  Offset _down = Offset.zero, _at = Offset.zero, _left = Offset.zero;
  bool _sideways = false;
  Timer? _hold, _answer;

  /// The last tap: a second one close by is a double click at one place.
  Offset? _tapped;
  Duration _tapTime = Duration.zero;

  void down(PointerDownEvent event) {
    if (_finger != null) {
      // A second finger only scrolls.
      if (_doing == _Doing.waiting) _scroll();
      return;
    }
    _finger = event.pointer;
    _down = _at = event.localPosition;
    if (window.holdsMouse) {
      _doing = _Doing.turning;
      return;
    }
    _doing = _Doing.waiting;
    // Windows answers with what a finger does here.
    _point(_down, 0);
    _hold = Timer(kLongPressTimeout, () {
      if (_doing != _Doing.waiting) return;
      _doing = _Doing.held;
      onHold?.call();
    });
  }

  void move(PointerMoveEvent event) {
    if (event.pointer != _finger) return;
    final before = _at;
    _at = event.localPosition;
    final moved = (_at - _down).distance > kTouchSlop;
    switch (_doing) {
      case _Doing.waiting:
        if (moved) _decide(_looks);
      case _Doing.held:
        if (moved) _drag();
      case _Doing.dragging:
        _point(_at, kPrimaryButton);
      case _Doing.scrolling:
        _wheel(_at - before);
      case _Doing.turning:
        _point(_at, 0, moved: (_at - before) * devicePixelRatio);
      case _Doing.nothing:
    }
  }

  /// Scrolls or drags, once Windows said which.
  void _decide(int looks) {
    if (_doing != _Doing.waiting || (_answer?.isActive ?? false)) return;
    final (x, y) = _pixels(_down);
    final touch = window.touch;
    final known = touch != null && touch.x == x && touch.y == y;
    if (known && touch.drags) {
      _drag();
    } else if (known || looks == 0) {
      _scroll();
    } else {
      _answer = Timer(_look, () => _decide(looks - 1));
    }
  }

  void _drag() {
    _stopWaiting();
    _doing = _Doing.dragging;
    _point(_down, 0);
    _point(_down, kPrimaryButton);
    _point(_at, kPrimaryButton);
  }

  void _scroll() {
    _stopWaiting();
    _doing = _Doing.scrolling;
    final moved = _at - _down;
    _sideways = moved.dx.abs() > moved.dy.abs();
    _left = Offset.zero;
    _wheel(moved);
  }

  /// Moves the content along with the finger.
  void _wheel(Offset moved) {
    _left += moved * ratio;
    // At 96 dots an inch Windows has one pixel to the point.
    final step = _step * ratio;
    final way = _sideways ? _left.dx : _left.dy;
    final steps = way ~/ step;
    if (steps == 0) return;
    _left -= _sideways ? Offset(steps * step, 0) : Offset(0, steps * step);
    window.wheel(
      (_sideways ? -steps : steps) * _stepWheel,
      sideways: _sideways,
    );
  }

  void up(PointerUpEvent event) {
    if (event.pointer != _finger) return;
    final doing = _doing;
    _end();
    switch (doing) {
      case _Doing.waiting:
        // Windows hadn't answered yet about a finger that moved.
        if ((_at - _down).distance > kTouchSlop) return;
        var at = _down;
        if (_tapped case final last?
            when event.timeStamp - _tapTime < kDoubleTapTimeout &&
                (at - last).distance < kDoubleTapSlop) {
          at = last;
        }
        _tapped = at;
        _tapTime = event.timeStamp;
        _click(at, kPrimaryButton);
        onTap?.call();
      case _Doing.held:
        _click(_down, kSecondaryButton);
      case _Doing.dragging:
        _point(event.localPosition, 0);
      case _Doing.turning:
        if ((_at - _down).distance <= kTouchSlop) _click(_at, kPrimaryButton);
      case _Doing.scrolling || _Doing.nothing:
    }
  }

  void cancel(PointerCancelEvent event) {
    if (event.pointer != _finger) return;
    if (_doing == _Doing.dragging) _point(_at, 0);
    _end();
  }

  void _end() {
    _stopWaiting();
    _finger = null;
    _doing = _Doing.nothing;
  }

  void _stopWaiting() {
    _hold?.cancel();
    _answer?.cancel();
  }

  void _click(Offset at, int button) {
    _point(at, 0);
    _point(at, button);
    _point(at, 0);
  }

  (int, int) _pixels(Offset at) {
    final pixel = window.toPicture(at * devicePixelRatio);
    return (pixel.dx.floor(), pixel.dy.floor());
  }

  void _point(Offset at, int buttons, {Offset moved = Offset.zero}) {
    final (x, y) = _pixels(at);
    window.point(x, y, buttons, moved: moved);
  }

  /// Lets go of whatever is held, such as when the window goes away.
  void dispose() {
    if (_doing == _Doing.dragging) _point(_at, 0);
    _end();
  }
}

enum _Doing { nothing, waiting, held, dragging, scrolling, turning }
