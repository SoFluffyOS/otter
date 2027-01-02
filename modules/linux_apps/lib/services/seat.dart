part of 'compositor.dart';

/// The pointer and keyboard: each program's devices, which window has
/// each, and the modifier keys held.
class _Seat {
  _Seat(this.compositor);
  final LinuxCompositor compositor;

  final _pointers = <Client, List<WlPointer>>{};
  final _keyboards = <Client, List<WlKeyboard>>{};
  final _touches = <Client, List<WlTouch>>{};

  /// The surface each finger went down on, and where that surface's
  /// top-left sits in its window, so the finger's moves land in it.
  final _fingers =
      <
        int,
        ({
          LinuxSurface surface,
          double dx,
          double dy,
          LinuxWindow window,
          int serial,
        })
      >{};
  LinuxSurface? _pointed;
  LinuxWindow? _pointedWindow;
  LinuxWindow? _focused;

  /// Whether the person is in [_focused] now, and not in something of
  /// Otter's, such as the launcher.
  bool _present = false;

  late final holds = _PointerHolds(this);
  late final pens = _Pens(this);

  /// The surface keyboards last entered.
  LinuxSurface? _keyboardOn;

  /// A press that dismissed popups; its release goes nowhere.
  bool _swallowRelease = false;
  final _held = <int>{};

  /// The pointer's buttons held down.
  final _pressed = <int>{};

  /// What's being dragged out of a program's window, if anything.
  LinuxDrag? _drag;

  /// [client] wants what the person holds, [source], dragged from here:
  /// the finger that went down at [serial], or the pointer.
  void startDrag(
    Client client,
    _Source? source,
    LinuxSurface? icon,
    int serial,
  ) {
    final finger = _fingers.entries
        .where(
          (entry) =>
              entry.value.serial == serial &&
              entry.value.surface._resource.client == client,
        )
        .firstOrNull;
    final window = finger != null
        ? finger.value.window
        : _pressed.isNotEmpty && _pointedWindow?.client == client
        ? _pointedWindow
        : null;
    if (_drag != null || window == null) {
      // The person let go already.
      source?.cancel();
      return;
    }
    if (finger != null) {
      _fingers.remove(finger.key);
      if (pens._down == finger.key) pens.leave();
    } else {
      _leaveSurface();
      _pressed.clear();
    }
    final drag = _drag = LinuxDrag._(
      this,
      source,
      client,
      window: window,
      finger: finger?.key,
      icon: icon,
    );
    icon
      ?.._role = _DataDeviceHandler._dragRole
      .._onShift = drag._shiftIcon;
  }

  /// The person drags files out of Otter's Files, which programs know by
  /// [paths]; null while something else is dragged.
  LinuxDrag? startFilesDrag(List<String> paths) => _drag != null
      ? null
      : _drag = LinuxDrag._(
          this,
          _FilesSource(paths),
          null,
          window: null,
          finger: null,
        );

  /// An X program lets the person drag what it holds out of the window the
  /// pointer is pressed in; null when nothing is pressed any more. The
  /// program keeps the pointer: it follows it over the X screen itself.
  LinuxDrag? startXDrag(_XDrags drags) {
    final window = _pointedWindow, surface = _pointed;
    if (_drag != null ||
        _pressed.isEmpty ||
        window == null ||
        surface == null ||
        !window.isX) {
      return null;
    }
    final source = _XDragSource(drags);
    return source.drag = _drag = LinuxDrag._(
      this,
      source,
      surface._resource.client,
      window: window,
      finger: null,
    );
  }

  /// Where [_pointed]'s top-left is in its window, in points.
  double _pointedX = 0, _pointedY = 0;

  /// Where the pointer was last sent to, inside its window or out of it,
  /// from the window's top-left, in the pixels its program draws in.
  (double, double) _pointer = (0, 0);

  /// Tells the program a button is pressed in that the pointer is at
  /// ([x], [y]) in its window, though that's outside of it.
  void _followOutside(double x, double y) {
    final surface = _pointed;
    if (surface == null || surface._resource.destroyed) return;
    final scale = surface._onX ? compositor.xScale : 1.0;
    _pointer = (x * scale, y * scale);
    final time = _time;
    for (final pointer in _pointersOf(surface._resource.client)) {
      pointer.sendMotion(
        time,
        (x - _pointedX) * scale,
        (y - _pointedY) * scale,
      );
      _frame(pointer);
    }
  }

  /// Lets go of the buttons pressed, wherever the pointer is.
  void _letGoOutside() {
    final surface = _pointed;
    if (surface == null || surface._resource.destroyed) return _pressed.clear();
    final serial = _serial, time = _time;
    for (final pointer in _pointersOf(surface._resource.client)) {
      for (final button in _pressed) {
        pointer.sendButton(serial, time, button, WlPointerButtonState.released);
      }
      _frame(pointer);
    }
    _pressed.clear();
  }

  /// A program took back what it copied or let the person drag.
  void forgetSource(_Source source) {
    if (_drag case final drag? when drag._source == source) drag.cancel();
  }

  int _locked = 0;

  int get _time => DateTime.now().millisecondsSinceEpoch & 0xffffffff;
  int get _serial => compositor.server.nextSerial();

  void addPointer(WlPointer pointer) {
    final list = _pointers.putIfAbsent(pointer.client, () => []);
    list.add(pointer);
    pointer
      ..handler = _PointerHandler(this)
      ..onDestroy(() => list.remove(pointer));
  }

  /// [client] picked [shape] for the pointer, which counts while the
  /// pointer is over one of its windows.
  void setCursor(Client client, int shape) {
    final window = _pointedWindow;
    if (window == null || window.client != client) return;
    window.cursor = shape;
  }

  void setCursorPicture(Client client, LinuxSurface surface, int x, int y) {
    final window = _pointedWindow;
    if (window == null || window.client != client) return;
    // An X program's pointer is as big as the X screen's pixels make it.
    surface._onX = window.isX;
    final scale = window.isX ? compositor.xScale : 1;
    window._showCursor(surface, (x / scale).round(), (y / scale).round());
  }

  /// The program moved its pointer picture by ([dx], [dy]): its tip stays
  /// where it was in the picture's content.
  void shiftCursor(LinuxSurface surface, int dx, int dy) {
    for (final window in compositor.windows) {
      if (window.cursorPicture case (:final x, :final y, surface: final s)
          when s == surface) {
        window._showCursor(surface, x - dx, y - dy);
      }
    }
  }

  /// The program destroyed its pointer picture: the arrow stands in.
  void cursorGone(LinuxSurface surface) {
    for (final window in compositor.windows) {
      if (window.cursorPicture?.surface == surface) {
        window.cursor = WpCursorShapeDeviceV1Shape.defaultValue;
      }
    }
  }

  void addKeyboard(WlKeyboard keyboard) {
    final list = _keyboards.putIfAbsent(keyboard.client, () => []);
    list.add(keyboard);
    keyboard
      ..handler = _KeyboardHandler()
      ..onDestroy(() => list.remove(keyboard));
    final file = compositor.keymap;
    if (file == null) {
      return;
    }
    // Each keyboard gets its own descriptor of the keymap, which it maps.
    final fd = Fd(file.openSync());
    keyboard.sendKeymap(WlKeyboardKeymapFormat.xkbV1, fd, file.lengthSync());
    fd.close();
    if (keyboard.version >= 4) {
      keyboard.sendRepeatInfo(25, 500);
    }
    if (_keyboardOn case final surface?
        when surface._resource.client == keyboard.client) {
      keyboard.sendEnter(_serial, surface._resource, Uint8List(0));
      _sendModifiers(keyboard);
    }
  }

  List<WlPointer> _pointersOf(Client client) => _pointers[client] ?? const [];

  void addTouch(WlTouch touch) {
    final list = _touches.putIfAbsent(touch.client, () => []);
    list.add(touch);
    touch.onDestroy(() => list.remove(touch));
  }

  /// Whether [window]'s program takes fingers as touches: it asked for
  /// the touchscreen. Otherwise a finger is the pointer's left button.
  /// Xwayland asks for every X program, and most of them only follow the
  /// pointer, so X windows get the pointer.
  bool takesTouch(LinuxWindow window) =>
      !window.isX && (_touches[window.client]?.isNotEmpty ?? false);

  List<WlTouch> _touchesOf(LinuxSurface surface) => surface._resource.destroyed
      ? const []
      : _touches[surface._resource.client] ?? const [];

  /// Finger [id] went down at ([x], [y]) in [window]'s surface.
  void touchDown(LinuxWindow window, int id, double x, double y) {
    if (window.closed) return;
    _typed = false;
    final hit = window._hit(x, y);
    // A finger outside a grabbing menu closes the menus and nothing else.
    if (window._popups.any((popup) => popup.grabbed) &&
        hit?.$1._outermost._popup == null) {
      window.dismissPopups();
      return;
    }
    if (hit == null) return;
    final (surface, sx, sy) = hit;
    final serial = _serial;
    _fingers[id] = (
      surface: surface,
      dx: x - sx,
      dy: y - sy,
      window: window,
      serial: serial,
    );
    final time = _time;
    for (final touch in _touchesOf(surface)) {
      touch
        ..sendDown(serial, time, surface._resource, id, sx, sy)
        ..sendFrame();
    }
  }

  /// Finger [id] moved to ([x], [y]) in its window's surface; it stays
  /// with the surface it went down on.
  void touchMove(int id, double x, double y) {
    final finger = _fingers[id];
    if (finger == null) return;
    final time = _time;
    for (final touch in _touchesOf(finger.surface)) {
      touch
        ..sendMotion(time, id, x - finger.dx, y - finger.dy)
        ..sendFrame();
    }
  }

  /// Finger [id] lifted.
  void touchUp(int id) {
    final finger = _fingers.remove(id);
    if (finger == null) return;
    final serial = _serial;
    final time = _time;
    for (final touch in _touchesOf(finger.surface)) {
      touch
        ..sendUp(serial, time, id)
        ..sendFrame();
    }
  }

  /// Otter took finger [id] for itself, as a gesture: the program drops
  /// every finger it has.
  void touchCancel(int id) {
    final finger = _fingers.remove(id);
    if (finger == null) return;
    final client = finger.surface._resource.client;
    _fingers.removeWhere((_, f) => f.surface._resource.client == client);
    for (final touch in _touchesOf(finger.surface)) {
      touch.sendCancel();
    }
  }

  /// Moves the pointer to ([x], [y]) in [window]'s surface: onto the
  /// surface there, which may be one of its subsurfaces. The mouse went
  /// [dx] and [dy].
  void move(LinuxWindow window, double x, double y, double dx, double dy) {
    if (window.closed || _drag != null) {
      return;
    }
    if (_pointed case final surface?
        when holds.held.value && _pointedWindow == window) {
      final scale = surface._onX ? compositor.xScale : 1.0;
      holds.moved(surface, dx * scale, dy * scale);
      _pointersOf(surface._resource.client).forEach(_frame);
      return;
    }
    final hit = window._hit(x, y);
    if (hit == null) {
      // A program keeps the pointer it's pressed in, as when selecting text
      // past the edge.
      if (_pressed.isNotEmpty && _pointedWindow == window) {
        return _followOutside(x, y);
      }
      leave(window);
      return;
    }
    final (surface, sx, sy) = hit;
    final scale = surface._onX ? compositor.xScale : 1.0;
    _pointedX = x - sx / scale;
    _pointedY = y - sy / scale;
    _pointer = (x * scale, y * scale);
    final pointers = _pointersOf(surface._resource.client);
    if (_pointed != surface) {
      _leaveSurface();
      _pointed = surface;
      _pointedWindow = window;
      final serial = _serial;
      for (final pointer in pointers) {
        pointer.sendEnter(serial, surface._resource, sx, sy);
        _frame(pointer);
      }
      holds.check();
      return;
    }
    final time = _time;
    holds.moved(surface, dx * scale, dy * scale);
    for (final pointer in pointers) {
      pointer.sendMotion(time, sx, sy);
      _frame(pointer);
    }
  }

  /// The pointers that hear about [window], when the pointer is on it.
  List<WlPointer> _onWindow(LinuxWindow window) {
    final surface = _pointed;
    if (window.closed || surface == null || _pointedWindow != window) {
      return const [];
    }
    return _pointersOf(surface._resource.client);
  }

  void button(LinuxWindow window, int button, {required bool pressed}) {
    pressed ? _pressed.add(button) : _pressed.remove(button);
    _typed = false;
    if (!pressed && _swallowRelease) {
      _swallowRelease = false;
      return;
    }
    // A press outside a grabbing menu closes the menus and nothing else.
    if (pressed && window._popups.any((popup) => popup.grabbed)) {
      final popup = _pointed?._outermost._popup;
      if (_pointedWindow != window || popup == null) {
        window.dismissPopups();
        _swallowRelease = true;
        return;
      }
    }
    final pointers = _onWindow(window);
    if (pointers.isEmpty) {
      return;
    }
    final serial = _serial;
    final time = _time;
    for (final pointer in pointers) {
      pointer.sendButton(
        serial,
        time,
        button,
        pressed ? WlPointerButtonState.pressed : WlPointerButtonState.released,
      );
      _frame(pointer);
    }
  }

  void scroll(LinuxWindow window, double dx, double dy) {
    final pointers = _onWindow(window);
    if (pointers.isEmpty) {
      return;
    }
    final time = _time;
    for (final pointer in pointers) {
      if (dy != 0) {
        pointer.sendAxis(time, WlPointerAxis.verticalScroll, dy);
      }
      if (dx != 0) {
        pointer.sendAxis(time, WlPointerAxis.horizontalScroll, dx);
      }
      _frame(pointer);
    }
  }

  void leave(LinuxWindow? window) {
    pens.left(window);
    // A held mouse isn't anywhere.
    if (window != null && _pointedWindow == window && !holds.held.value) {
      _leaveSurface();
    }
  }

  void _leaveSurface() {
    final surface = _pointed;
    _pointed = null;
    _pointedWindow = null;
    holds.check();
    if (surface == null || surface._resource.destroyed) {
      return;
    }
    final serial = _serial;
    for (final pointer in _pointersOf(surface._resource.client)) {
      pointer.sendLeave(serial, surface._resource);
      _frame(pointer);
    }
  }

  void focus(LinuxWindow window) {
    if (window.closed) {
      return;
    }
    _focused = window;
    _present = true;
    refocus();
    holds.check();
    // Something may have been copied outside Linux programs since.
    unawaited(compositor._selection.refresh());
  }

  /// Moves the keyboard to where it belongs: the focused window's topmost
  /// grabbing popup, or the window.
  void refocus() {
    final window = _focused;
    LinuxSurface? target;
    if (window != null && !window.closed) {
      target = window.surface;
      for (final popup in window._popups) {
        if (popup.grabbed) target = popup.surface;
      }
    }
    if (target == _keyboardOn) {
      return;
    }
    final old = _keyboardOn;
    if (old != null && !old._resource.destroyed) {
      final serial = _serial;
      for (final keyboard in _keyboards[old._resource.client] ?? const []) {
        keyboard.sendLeave(serial, old._resource);
      }
    }
    _keyboardOn = target;
    if (target != null) {
      final serial = _serial;
      for (final keyboard in _keyboards[target._resource.client] ?? const []) {
        keyboard.sendEnter(serial, target._resource, Uint8List(0));
        _sendModifiers(keyboard);
      }
    }
    compositor
      .._textFocus(old, target)
      .._selection.focus(target?._resource.client);
  }

  void key(LinuxWindow window, int key, {required bool pressed}) {
    focus(window);
    _key(key, pressed: pressed);
  }

  /// Lets go of every key held in [window], which loses the keyboard to one
  /// of Otter's own: it won't hear them go up, and a Ctrl it still counts
  /// as held would change the next key.
  void letGo(LinuxWindow window) {
    if (_focused != window) return;
    _present = false;
    holds.check();
    for (final key in _held.toList()) {
      _key(key, pressed: false);
    }
  }

  /// Whether the last thing the person did was press a key, not point.
  bool _typed = false;

  void _key(int key, {required bool pressed}) {
    _typed = true;
    final before = _modifiers;
    if (pressed) {
      _held.add(key);
      if (key == _capsLock) {
        _locked ^= _lockBit;
      }
    } else {
      _held.remove(key);
    }
    final serial = _serial;
    final time = _time;
    final changed = _modifiers != before || key == _capsLock;
    for (final keyboard
        in _keyboards[_keyboardOn?._resource.client] ?? const <WlKeyboard>[]) {
      keyboard.sendKey(
        serial,
        time,
        key,
        pressed ? WlKeyboardKeyState.pressed : WlKeyboardKeyState.released,
      );
      if (changed) {
        _sendModifiers(keyboard);
      }
    }
  }

  static const _capsLock = 58;
  static const _lockBit = 1 << 1;

  /// The modifier bits of the keys held, in the keymap's order: Shift,
  /// Lock, Control, Mod1 (Alt), Mod2, Mod3, Mod4 (Super), Mod5.
  int get _modifiers {
    var bits = 0;
    for (final key in _held) {
      bits |= switch (key) {
        42 || 54 => 1 << 0,
        29 || 97 => 1 << 2,
        56 || 100 => 1 << 3,
        125 || 126 => 1 << 6,
        _ => 0,
      };
    }
    return bits;
  }

  void _sendModifiers(WlKeyboard keyboard) =>
      keyboard.sendModifiers(_serial, _modifiers, 0, _locked, 0);

  void _frame(WlPointer pointer) {
    if (pointer.version >= 5) {
      pointer.sendFrame();
    }
  }

  void forgetSurface(LinuxSurface surface) {
    if (_drag case final drag? when drag._over == surface) drag._leave();
    pens.forgetSurface(surface);
    if (_pointed == surface) {
      _pointed = null;
      _pointedWindow = null;
    }
    if (_keyboardOn == surface) {
      _keyboardOn = null;
      compositor._textFieldChanged();
    }
    holds.forget(surface);
  }

  void forget(LinuxWindow window) {
    if (_drag case final drag? when drag.window == window) drag.cancel();
    pens.forget(window);
    if (_pointedWindow == window) {
      _pointed = null;
      _pointedWindow = null;
    }
    if (_focused == window) {
      _focused = null;
      _keyboardOn = null;
    }
    holds.check();
  }
}

class _SeatHandler extends WlSeatHandler {
  _SeatHandler(this.seat);
  final _Seat seat;

  @override
  void getPointer(WlSeat resource, WlPointer id) => seat.addPointer(id);

  @override
  void getKeyboard(WlSeat resource, WlKeyboard id) => seat.addKeyboard(id);

  @override
  void getTouch(WlSeat resource, WlTouch id) => seat.addTouch(id);
}

class _PointerHandler extends WlPointerHandler {
  _PointerHandler(this.seat);
  final _Seat seat;

  @override
  void setCursor(
    WlPointer resource,
    int serial,
    WlSurface? surface,
    int hotspotX,
    int hotspotY,
  ) {
    if (surface == null) {
      seat.setCursor(resource.client, LinuxWindow.noCursor);
      return;
    }
    final picture = _surfaceOf(surface);
    if (picture._role == null) {
      picture
        .._role = 'cursor'
        .._onShift = (dx, dy) => seat.shiftCursor(picture, dx, dy);
      surface.onDestroy(() => seat.cursorGone(picture));
    } else if (picture._role != 'cursor') {
      resource.postError(WlPointerError.role, 'the surface has another role');
      return;
    }
    seat.setCursorPicture(resource.client, picture, hotspotX, hotspotY);
  }
}

class _CursorShapeManagerHandler extends WpCursorShapeManagerV1Handler {
  _CursorShapeManagerHandler(this.seat);
  final _Seat seat;

  @override
  void getPointer(
    WpCursorShapeManagerV1 resource,
    WpCursorShapeDeviceV1 cursorShapeDevice,
    WlPointer pointer,
  ) => cursorShapeDevice.handler = _CursorShapeHandler(seat);
}

class _CursorShapeHandler extends WpCursorShapeDeviceV1Handler {
  _CursorShapeHandler(this.seat);
  final _Seat seat;

  @override
  void setShape(WpCursorShapeDeviceV1 resource, int serial, int shape) {
    final last = resource.version >= 2
        ? WpCursorShapeDeviceV1Shape.allResize
        : WpCursorShapeDeviceV1Shape.zoomOut;
    if (shape < WpCursorShapeDeviceV1Shape.defaultValue || shape > last) {
      resource.client.postError(
        resource,
        WpCursorShapeDeviceV1Error.invalidShape,
        'no cursor shape $shape',
      );
      return;
    }
    seat.setCursor(resource.client, shape);
  }
}

class _KeyboardHandler extends WlKeyboardHandler {}
