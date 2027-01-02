import 'dart:async';
import 'dart:ui' show Offset;

import 'package:otter_monitor/models/pointer_button.dart';

/// Where [TouchpadGestures] says what the fingers meant.
abstract interface class TouchpadSink {
  /// One finger moved by [dx], [dy] in [elapsed].
  void move(double dx, double dy, Duration elapsed);

  /// Two fingers moved together by [dx], [dy].
  void scroll(double dx, double dy);

  void click(PointerButton button);

  void press(PointerButton button);

  void release(PointerButton button);
}

/// Reads fingers on the phone the way a laptop reads its touchpad.
///
/// One finger moves the pointer. A tap clicks; tap, then touch again and
/// slide, drags. The button stays down for a moment after a tap, so that a
/// drag is one press: after a whole click, the drag's own press would be a
/// double click, which maximizes a window. Two fingers scroll, and a flick keeps scrolling for a
/// moment. A two-finger tap or a hold right-clicks, a three-finger tap
/// middle-clicks.
class TouchpadGestures {
  TouchpadGestures(
    this._sink, {
    this.tapToClick = true,
    this.hold = const Duration(milliseconds: 550),
    this.tap = const Duration(milliseconds: 220),
    this.again = const Duration(milliseconds: 200),
    this.slop = 10,
  });

  final TouchpadSink _sink;

  /// Whether a tap clicks.
  bool tapToClick;

  /// How long a still finger is held for a right-click.
  final Duration hold;

  /// The longest touch that is still a tap.
  final Duration tap;

  /// How long the button stays down after a tap, for a second touch that
  /// slides to drag.
  final Duration again;

  /// How far a finger may wander, in logical pixels, and still tap.
  final double slop;

  final _fingers = <int, Offset>{};
  final _movedAt = <int, Duration>{};
  Duration _downAt = Duration.zero;
  int _most = 0;
  double _travel = 0;
  bool _pressed = false;
  bool _dragging = false;
  bool _held = false;
  bool _clicks = true;
  Timer? _holdTimer;
  Timer? _releaseTimer;

  // The last two-finger moves, for a flick.
  final _recent = <(Duration, Offset)>[];
  Timer? _glide;
  Offset _velocity = Offset.zero;

  /// Whether a drag moves the pointer with the primary button down.
  bool get dragging => _dragging;

  /// Whether a flick still scrolls.
  bool get gliding => _glide != null;

  /// A finger landed. Without [clicks], the touch it begins moves and scrolls
  /// but clicks nothing.
  void down(int pointer, Offset position, Duration time, {bool clicks = true}) {
    _stopGlide();
    if (_fingers.isEmpty) {
      _downAt = time;
      _most = 0;
      _travel = 0;
      _held = false;
      _clicks = clicks;
      _recent.clear();
      // A tap just before still has the button down: this finger drags, or
      // taps again.
      _releaseTimer?.cancel();
      _releaseTimer = null;
      if (!_pressed && clicks) _holdTimer = Timer(hold, _onHold);
    }
    _fingers[pointer] = position;
    _movedAt[pointer] = time;
    if (_fingers.length > _most) _most = _fingers.length;
    if (_fingers.length > 1) {
      _cancelHold();
      if (!_dragging) _release();
    }
  }

  void moveTo(int pointer, Offset position, Duration time) {
    final from = _fingers[pointer];
    if (from == null) return;
    final delta = position - from;
    final elapsed = time - (_movedAt[pointer] ?? time);
    _fingers[pointer] = position;
    _movedAt[pointer] = time;
    _travel += delta.distance;
    if (_travel > slop) _cancelHold();
    if (_most == 1) {
      if (_pressed && !_dragging) {
        // A second tap clicks where the first did.
        if (_travel <= slop) return;
        _dragging = true;
      }
      _sink.move(delta.dx, delta.dy, elapsed);
      return;
    }
    if (_fingers.length == 2) {
      // Each finger reports its own move; together they are one scroll.
      final share = delta / 2;
      _recent.add((time, share));
      _recent.removeWhere(
        (e) => time - e.$1 > const Duration(milliseconds: 80),
      );
      _sink.scroll(share.dx, share.dy);
    }
  }

  void up(int pointer, Duration time) {
    if (_fingers.remove(pointer) == null) return;
    _movedAt.remove(pointer);
    if (_fingers.length == 1 && _most == 2 && _travel > slop) _startGlide(time);
    if (_fingers.isNotEmpty) return;
    _cancelHold();
    final quick = time - _downAt <= tap;
    final still = _travel <= slop;
    // The end of a drag, or of the first tap of two.
    final dragged = _dragging;
    _release();
    if (dragged || _held || !_clicks || !quick || !still) return;
    switch (_most) {
      case 1 when tapToClick:
        _pressed = true;
        _sink.press(PointerButton.primary);
        _releaseTimer = Timer(again, _release);
      case 2:
        _sink.click(PointerButton.secondary);
      case 3:
        _sink.click(PointerButton.middle);
    }
  }

  void cancel(int pointer) {
    _fingers.remove(pointer);
    _movedAt.remove(pointer);
    if (_fingers.isNotEmpty) return;
    _cancelHold();
    _release();
  }

  void _release() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _dragging = false;
    if (!_pressed) return;
    _pressed = false;
    _sink.release(PointerButton.primary);
  }

  void _onHold() {
    _holdTimer = null;
    if (_fingers.length != 1 || _travel > slop) return;
    _held = true;
    _sink.click(PointerButton.secondary);
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  void _startGlide(Duration time) {
    if (_recent.length < 2) return;
    final span = time - _recent.first.$1;
    final ms = span.inMicroseconds / 1000;
    if (ms <= 0) return;
    final sum = _recent.fold(Offset.zero, (s, e) => s + e.$2);
    // Logical pixels a frame of 16 ms.
    _velocity = sum / ms * 16;
    if (_velocity.distance < 2) return;
    _glide = Timer.periodic(const Duration(milliseconds: 16), (_) {
      _velocity *= .92;
      if (_velocity.distance < .5) {
        _stopGlide();
        return;
      }
      _sink.scroll(_velocity.dx, _velocity.dy);
    });
  }

  void _stopGlide() {
    _glide?.cancel();
    _glide = null;
  }

  void dispose() {
    _cancelHold();
    _stopGlide();
    _release();
  }
}
