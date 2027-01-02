part of 'compositor.dart';

/// What a pen does at a moment, for programs that know pens.
@immutable
class LinuxPen {
  const LinuxPen(
    this.x,
    this.y, {
    this.pressure,
    this.tilt = (x: 0, y: 0),
    this.eraser = false,
    this.lowerButton = false,
    this.upperButton = false,
  });

  /// The [tilt] of a pen that Android says leans by [lean] from upright and
  /// points to [direction], both in radians. Pointing away from the person
  /// is 0, and to the right is more.
  static ({double x, double y}) tiltOf(double lean, double direction) {
    double degrees(double part) =>
        math.atan2(part * math.sin(lean), math.cos(lean)) * 180 / math.pi;
    return (x: degrees(-math.sin(direction)), y: degrees(math.cos(direction)));
  }

  /// Where its tip is in the window, in the window's pixels.
  final double x, y;

  /// How hard it presses, from 0 to 1. Null while it only hovers.
  final double? pressure;

  /// How far its top leans to the right and towards the person, in degrees.
  final ({double x, double y}) tilt;

  /// Whether it's the eraser at its other end.
  final bool eraser;
  final bool lowerButton, upperButton;

  Set<int> get _buttons => {if (lowerButton) 0x14b, if (upperButton) 0x14c};
}

/// The pen, which a program sees as one drawing tablet with two tools: the
/// pen and its eraser.
class _Pens {
  _Pens(this._seat);
  final _Seat _seat;
  final _tablets = <Client, List<_Tablet>>{};

  /// What the pen is over or pressed on, and where that is in its window,
  /// in points.
  LinuxSurface? _on;
  LinuxWindow? _window;
  double _dx = 0, _dy = 0;
  bool _eraser = false;

  /// The finger the pen counts as while it's down, for a drag.
  int? _down;
  var _pressed = const <int>{};

  /// Android doesn't tell when the pen is lifted out of reach: it only goes
  /// quiet.
  Timer? _gone;
  static const _quiet = Duration(seconds: 1);

  void add(ZwpTabletSeatV2 seat) {
    final tablet = _Tablet(seat);
    final list = _tablets.putIfAbsent(seat.client, () => [])..add(tablet);
    seat.onDestroy(() => list.remove(tablet));
  }

  bool takenBy(LinuxWindow window) =>
      _tablets[window.client]?.isNotEmpty ?? false;

  void down(LinuxWindow window, int finger, LinuxPen pen) {
    if (window.closed) return;
    _seat._typed = false;
    final hit = window._hit(pen.x, pen.y);
    // Outside a grabbing menu it closes the menus and nothing else.
    if (window._popups.any((popup) => popup.grabbed) &&
        hit?.$1._outermost._popup == null) {
      window.dismissPopups();
      return;
    }
    if (!_reach(window, hit, pen)) return;
    final serial = _seat._serial;
    _down = finger;
    _seat._fingers[finger] = (
      surface: _on!,
      dx: _dx,
      dy: _dy,
      window: window,
      serial: serial,
    );
    _tell(pen, (tool) => tool.sendDown(serial));
  }

  void move(LinuxWindow window, LinuxPen pen) {
    if (window.closed) return;
    if (_down == null) {
      // Its press closed a menu, or wasn't on anything.
      if (pen.pressure != null) return;
      if (!_reach(window, window._hit(pen.x, pen.y), pen)) return;
    }
    _tell(pen);
  }

  void up(LinuxPen pen) {
    if (_down == null) return;
    _seat._fingers.remove(_down);
    _down = null;
    _tell(pen, (tool) => tool.sendUp());
  }

  /// The pen went away, or Otter took it for something of its own.
  void leave() {
    _gone?.cancel();
    final surface = _on;
    if (surface == null) return;
    final wasDown = _down != null;
    _seat._fingers.remove(_down);
    _on = _window = _down = null;
    final time = _seat._time;
    for (final tool in _toolsOf(surface)) {
      _press(tool, const {});
      if (wasDown) tool.sendUp();
      tool
        ..sendProximityOut()
        ..sendFrame(time);
    }
    _pressed = const {};
  }

  /// The pen isn't over [window] any more.
  void left(LinuxWindow? window) {
    if (_window == window && _down == null) leave();
  }

  void forgetSurface(LinuxSurface surface) {
    if (_on == surface) leave();
  }

  void forget(LinuxWindow window) {
    if (_window == window) leave();
  }

  void dispose() => _gone?.cancel();

  /// Puts the pen over what it [hit]; false when that's nothing.
  bool _reach(
    LinuxWindow window,
    (LinuxSurface, double, double)? hit,
    LinuxPen pen,
  ) {
    if (hit == null) {
      leave();
      return false;
    }
    final (surface, sx, sy) = hit;
    final scale = _scaleOf(surface);
    _dx = pen.x - sx / scale;
    _dy = pen.y - sy / scale;
    if (_on == surface && _eraser == pen.eraser) return true;
    leave();
    _on = surface;
    _window = window;
    _eraser = pen.eraser;
    final serial = _seat._serial;
    for (final tablet in _tabletsOf(surface)) {
      tablet
          .tool(eraser: _eraser)
          ?.sendProximityIn(serial, tablet.tablet, surface._resource);
    }
    return true;
  }

  void _tell(LinuxPen pen, [void Function(ZwpTabletToolV2 tool)? also]) {
    final surface = _on!;
    final scale = _scaleOf(surface);
    final time = _seat._time;
    for (final tool in _toolsOf(surface)) {
      tool
        ..sendMotion((pen.x - _dx) * scale, (pen.y - _dy) * scale)
        ..sendTilt(pen.tilt.x, pen.tilt.y)
        ..sendPressure(((pen.pressure ?? 0) * 0xffff).round());
      also?.call(tool);
      _press(tool, pen._buttons);
      tool.sendFrame(time);
    }
    _pressed = pen._buttons;
    _gone?.cancel();
    if (_down == null) _gone = Timer(_quiet, leave);
  }

  void _press(ZwpTabletToolV2 tool, Set<int> now) {
    for (final button in _pressed.difference(now)) {
      tool.sendButton(
        _seat._serial,
        button,
        ZwpTabletToolV2ButtonState.released,
      );
    }
    for (final button in now.difference(_pressed)) {
      tool.sendButton(
        _seat._serial,
        button,
        ZwpTabletToolV2ButtonState.pressed,
      );
    }
  }

  double _scaleOf(LinuxSurface surface) =>
      surface._onX ? _seat.compositor.xScale : 1;

  List<_Tablet> _tabletsOf(LinuxSurface surface) =>
      _tablets[surface._resource.client] ?? const [];

  List<ZwpTabletToolV2> _toolsOf(LinuxSurface surface) => [
    for (final tablet in _tabletsOf(surface)) ?tablet.tool(eraser: _eraser),
  ];
}

/// The tablet one program sees.
class _Tablet {
  _Tablet(ZwpTabletSeatV2 seat) {
    T create<T extends Resource>(Interface iface) =>
        seat.client.create(iface.name, seat.version) as T;
    tablet = create(ZwpTabletV2.iface);
    seat.sendTabletAdded(tablet);
    tablet
      ..sendName('Otter pen')
      ..sendDone();
    ZwpTabletToolV2 tool(int type) {
      final tool = create<ZwpTabletToolV2>(ZwpTabletToolV2.iface);
      seat.sendToolAdded(tool);
      return tool
        ..sendType(type)
        ..sendCapability(ZwpTabletToolV2Capability.pressure)
        ..sendCapability(ZwpTabletToolV2Capability.tilt)
        ..sendDone();
    }

    _pen = tool(ZwpTabletToolV2Type.pen);
    _eraser = tool(ZwpTabletToolV2Type.eraser);
  }

  late final ZwpTabletV2 tablet;
  late final ZwpTabletToolV2 _pen, _eraser;

  /// Null when the program is done with it.
  ZwpTabletToolV2? tool({required bool eraser}) {
    final tool = eraser ? _eraser : _pen;
    return tool.destroyed || tablet.destroyed ? null : tool;
  }
}

class _TabletManagerHandler extends ZwpTabletManagerV2Handler {
  _TabletManagerHandler(this.pens);
  final _Pens pens;

  @override
  void getTabletSeat(
    ZwpTabletManagerV2 resource,
    ZwpTabletSeatV2 tabletSeat,
    WlSeat seat,
  ) => pens.add(tabletSeat);
}
