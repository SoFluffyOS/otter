import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:otter_monitor/models/pointer_button.dart';

/// Hands a pointer event to Flutter. The default puts it through the
/// binding, as the system's own mouse events go.
typedef PointerDispatch = void Function(PointerEvent event);

/// The monitor's pointer while the phone is its touchpad: where it is, and
/// the mouse events that moving it and its buttons make. They reach Otter's
/// own windows as a mouse would, and nothing outside Otter.
class RemotePointer extends ChangeNotifier {
  RemotePointer({PointerDispatch? dispatch, this.device = 7300})
    : _dispatch = dispatch ?? GestureBinding.instance.handlePointerEvent;

  final PointerDispatch _dispatch;

  /// The device id the events carry, apart from any real mouse.
  final int device;

  Size _bounds = Size.zero;
  Offset? _position;
  int _buttons = 0;
  int _pointer = 0;
  bool _added = false;

  /// Where the pointer is, or null before the phone first moves it.
  Offset? get position => _position;

  /// The buttons held now.
  int get buttons => _buttons;

  /// Whether a game holds the mouse. The pointer stays where it is then, and
  /// its events tell how far it would have gone, past any edge.
  bool held = false;

  /// Puts the pointer at [at], without an event.
  void place(Offset at) => _position = at;

  /// The monitor's size. The pointer stays inside it.
  Size get bounds => _bounds;
  set bounds(Size value) {
    if (value == _bounds) return;
    _bounds = value;
    final at = _position;
    if (at != null) {
      _position = _clamp(at);
      notifyListeners();
    }
  }

  Offset _clamp(Offset at) => Offset(
    at.dx.clamp(0, _bounds.width <= 0 ? 0 : _bounds.width - 1),
    at.dy.clamp(0, _bounds.height <= 0 ? 0 : _bounds.height - 1),
  );

  void _ensureAdded() {
    if (_added) return;
    _position ??= _bounds.center(Offset.zero);
    _dispatch(
      PointerAddedEvent(
        kind: PointerDeviceKind.mouse,
        device: device,
        position: _position!,
      ),
    );
    _added = true;
  }

  void moveBy(double dx, double dy) {
    _ensureAdded();
    final from = _position!;
    final to = held ? from : _clamp(from + Offset(dx, dy));
    final delta = held ? Offset(dx, dy) : to - from;
    if (delta == Offset.zero) return;
    _position = to;
    _dispatch(
      _buttons == 0
          ? PointerHoverEvent(
              kind: PointerDeviceKind.mouse,
              device: device,
              position: to,
              delta: delta,
            )
          : PointerMoveEvent(
              kind: PointerDeviceKind.mouse,
              device: device,
              pointer: _pointer,
              position: to,
              delta: delta,
              buttons: _buttons,
            ),
    );
    if (!held) notifyListeners();
  }

  static int _flag(PointerButton button) => switch (button) {
    PointerButton.primary => kPrimaryMouseButton,
    PointerButton.secondary => kSecondaryMouseButton,
    PointerButton.middle => kMiddleMouseButton,
    PointerButton.back => kBackMouseButton,
    PointerButton.forward => kForwardMouseButton,
  };

  void press(PointerButton button) {
    _ensureAdded();
    final flag = _flag(button);
    if (_buttons & flag != 0) return;
    final first = _buttons == 0;
    _buttons |= flag;
    if (first) {
      _pointer++;
      _dispatch(
        PointerDownEvent(
          kind: PointerDeviceKind.mouse,
          device: device,
          pointer: _pointer,
          position: _position!,
          buttons: _buttons,
        ),
      );
      return;
    }
    _dispatch(
      PointerMoveEvent(
        kind: PointerDeviceKind.mouse,
        device: device,
        pointer: _pointer,
        position: _position!,
        buttons: _buttons,
      ),
    );
  }

  void release(PointerButton button) {
    final flag = _flag(button);
    if (_buttons & flag == 0) return;
    _buttons &= ~flag;
    if (_buttons != 0) {
      _dispatch(
        PointerMoveEvent(
          kind: PointerDeviceKind.mouse,
          device: device,
          pointer: _pointer,
          position: _position!,
          buttons: _buttons,
        ),
      );
      return;
    }
    _dispatch(
      PointerUpEvent(
        kind: PointerDeviceKind.mouse,
        device: device,
        pointer: _pointer,
        position: _position!,
      ),
    );
  }

  void click(PointerButton button) {
    press(button);
    release(button);
  }

  /// Scrolls by [dx], [dy] as a wheel would: positive moves the view down
  /// and right.
  void scroll(double dx, double dy) {
    _ensureAdded();
    _dispatch(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        device: device,
        position: _position!,
        scrollDelta: Offset(dx, dy),
      ),
    );
  }

  /// Lets go of every button, as when the phone goes away mid-drag.
  void releaseAll() {
    for (final button in PointerButton.values) {
      release(button);
    }
  }

  /// Takes the pointer away, so nothing stays hovered under it. It comes
  /// back with the next event.
  void leave() {
    releaseAll();
    if (!_added) return;
    _added = false;
    _dispatch(
      PointerRemovedEvent(
        kind: PointerDeviceKind.mouse,
        device: device,
        position: _position ?? Offset.zero,
      ),
    );
  }

  @override
  void dispose() {
    leave();
    super.dispose();
  }
}
