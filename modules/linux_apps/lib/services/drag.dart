part of 'compositor.dart';

/// Something a program lets the person drag out of [window], or files from
/// Otter's Files, until it's dropped or let go. The pointer or finger that
/// started it moves it: the programs it passes over hear of the drag and not
/// of the pointer.
class LinuxDrag extends ChangeNotifier {
  LinuxDrag._(
    this._seat,
    this._source,
    this._client, {
    required this.window,
    required this.finger,
    this._icon,
  });

  final _Seat _seat;

  /// What's dragged; null for a drag only its own program knows about.
  final _DragSource? _source;
  final Client? _client;

  /// The window it started in; null for files from outside of them.
  final LinuxWindow? window;

  /// The finger it started with, or null for the pointer.
  final int? finger;

  /// The picture the program draws at the pointer's tip, if any.
  LinuxSurface? get icon => _icon;
  LinuxSurface? _icon;

  /// Where the picture's top-left is from the pointer's tip.
  ({int x, int y}) get iconOffset => _iconOffset;
  ({int x, int y}) _iconOffset = (x: 0, y: 0);

  /// Whether it was dropped or let go.
  bool get ended => _ended;
  bool _ended = false;

  /// Whether the person let go, and the X program it came from is yet to
  /// say what comes of it.
  bool get released => _released;
  bool _released = false;

  /// The surface it's over, and what its program was offered there.
  LinuxSurface? _over;
  var _offers = <_DragOffer>[];

  /// The X window it's over, if it takes drags.
  _XTarget? _xTarget;

  /// Whether the program under it takes it.
  bool get _takes => _offers.any((offer) => offer.takes);

  List<WlDataDevice> get _devices {
    final client = _over?._resource.client;
    if (client == null || client.closed) return const [];
    return _seat.compositor._selection._devices[client] ?? const [];
  }

  /// It's over [window] at ([x], [y]) in its points, or over no program's
  /// window.
  void move(LinuxWindow? window, double x, double y) {
    if (_ended || _released) return;
    if (_source case final _XDragSource source) {
      // X programs speak to each other, as far as they see who's in front.
      final target = window?._x;
      source._drags.cover(on: target == null);
      if (target != null) {
        target.raise();
        return _leave();
      }
      _wanted = (window, x, y);
      if (!source.ready) return;
    }
    _moveTo(window, x, y);
  }

  /// Where an X program's drag is, until the program told what it is.
  (LinuxWindow?, double, double) _wanted = (null, 0, 0);

  void _sourceReady() {
    final (window, x, y) = _wanted;
    if (!_ended && _over == null) _moveTo(window, x, y);
  }

  void _moveTo(LinuxWindow? window, double x, double y) {
    final hit = window == null || window.closed ? null : window._hit(x, y);
    if (hit == null) return _leave();
    final (surface, sx, sy) = hit;
    if (surface == _over) {
      final time = _seat._time;
      _xTarget?.move(sx, sy);
      for (final device in _devices) {
        device.sendMotion(time, sx, sy);
      }
      return;
    }
    _leave();
    final source = _source;
    // A drag without data is its own program's business.
    if (source == null && surface._resource.client != _client) return;
    _over = surface;
    if (source != null) {
      _xTarget = _seat.compositor._xwm?._targetFor(surface, source)
        ?..move(sx, sy);
    }
    for (final device in _devices) {
      final offer = source == null ? null : _offer(device, source);
      device.sendEnter(_seat._serial, surface._resource, sx, sy, offer);
    }
  }

  /// The pointer is at ([x], [y]) from the top-left of the window the drag
  /// started in, which may be far outside. An X program follows it there
  /// itself.
  void follow(double x, double y) {
    if (_ended || _released || _source is! _XDragSource) return;
    _seat._followOutside(x, y);
    _placeXIcon();
  }

  WlDataOffer _offer(WlDataDevice device, _DragSource source) {
    final offer = device.client.create(
      WlDataOffer.iface.name,
      device.version,
    ) as WlDataOffer;
    final handler = _DragOffer(this, source, offer);
    offer.handler = handler;
    _offers.add(handler);
    device.sendDataOffer(offer);
    for (final type in source.types) {
      offer.sendOffer(type);
    }
    if (offer.version >= 3) offer.sendSourceActions(source.dragActions);
    return offer;
  }

  void _leave() {
    if (_over == null) return;
    _xTarget?.leave();
    _xTarget = null;
    for (final device in _devices) {
      device.sendLeave();
    }
    _over = null;
    _offers = [];
  }

  /// The pointer or finger let go of it: the program under it gets it, if
  /// it takes it.
  void drop() {
    if (_ended || _released) return;
    if (_source case final _XDragSource source) {
      // The program hears of the button and then drops it, or not.
      _released = true;
      _seat._letGoOutside();
      if (!source._drags._covering) return cancel();
      _late = Timer(const Duration(seconds: 2), cancel);
      notifyListeners();
      return;
    }
    _dropNow();
  }

  /// Ends the wait for the X program after the person let go.
  Timer? _late;

  void _dropNow() {
    if (_ended) return;
    final source = _source;
    if (_xTarget case final target?) {
      // It's told the end when the X program is done.
      _xTarget = null;
      target.drop();
      return _end();
    }
    final taken = _offers.where((offer) => offer.takes).firstOrNull;
    if (_over == null || (source != null && taken == null)) return cancel();
    source?.dropPerformed();
    taken?.dropped = true;
    for (final device in _devices) {
      device.sendDrop();
    }
    _end();
  }

  /// Lets go of it: no program gets it.
  void cancel() {
    if (_ended) return;
    _end();
    _source?.cancel();
  }

  void _end() {
    _leave();
    _late?.cancel();
    _iconStill?.cancel();
    _ended = true;
    if (_seat._drag == this) _seat._drag = null;
    notifyListeners();
  }

  void _shiftIcon(int dx, int dy) {
    _iconOffset = (x: _iconOffset.x + dx, y: _iconOffset.y + dy);
    notifyListeners();
  }

  /// The X window that shows the picture an X program draws for it.
  _XWindow? _xIcon;
  Timer? _iconStill;

  void _showXIcon(_XWindow window, LinuxSurface surface) {
    if (_ended) return;
    _xIcon = window;
    _icon = surface;
    _measureXIcon();
  }

  void _hideXIcon(_XWindow window) {
    if (_xIcon != window) return;
    _xIcon = null;
    _icon = null;
    notifyListeners();
  }

  /// The program moves its picture after the pointer, and so late. How far
  /// apart they are is right once both stand still.
  void _placeXIcon() {
    if (_xIcon == null) return;
    _iconStill?.cancel();
    _iconStill = Timer(const Duration(milliseconds: 80), _measureXIcon);
  }

  void _measureXIcon() {
    final icon = _xIcon, from = window?._x;
    if (icon == null || from == null || _ended) return;
    final scale = _seat.compositor.xScale;
    final (x, y) = _seat._pointer;
    _iconOffset = (
      x: ((icon.x - from.x - x) / scale).round(),
      y: ((icon.y - from.y - y) / scale).round(),
    );
    notifyListeners();
  }
}

/// What's dragged, as offered to the program it's over.
class _DragOffer extends WlDataOfferHandler {
  _DragOffer(this.drag, this.source, this.resource);
  final LinuxDrag drag;
  final _DragSource source;
  final WlDataOffer resource;

  /// Whether the program takes one of the types, where it is now.
  bool accepted = false;

  /// What the program can do with it, and would rather. Old programs only
  /// copy.
  late int _actions = resource.version >= 3
      ? WlDataDeviceManagerDndAction.none
      : WlDataDeviceManagerDndAction.copy;
  int _preferred = WlDataDeviceManagerDndAction.none;

  /// What will be done with it: what both programs can.
  int _action = WlDataDeviceManagerDndAction.none;

  /// Whether this is the offer that was dropped, and its end was told.
  bool dropped = false;
  bool _finished = false;

  bool get takes => accepted && _chosen != WlDataDeviceManagerDndAction.none;

  int get _chosen {
    final both = _actions & source.dragActions;
    if (_preferred & both != 0) return _preferred;
    return const [
          WlDataDeviceManagerDndAction.copy,
          WlDataDeviceManagerDndAction.move,
          WlDataDeviceManagerDndAction.ask,
        ].where((action) => both & action != 0).firstOrNull ??
        WlDataDeviceManagerDndAction.none;
  }

  @override
  void accept(WlDataOffer resource, int serial, String? mimeType) {
    if (dropped || !drag._offers.contains(this)) return;
    accepted = mimeType != null;
    source.targeted(mimeType);
  }

  @override
  void setActions(WlDataOffer resource, int dndActions, int preferredAction) {
    _actions = dndActions;
    _preferred = preferredAction;
    final action = _chosen;
    if (action == _action || source.gone) return;
    _action = action;
    if (resource.version >= 3) resource.sendAction(action);
    source.chosen(action);
  }

  @override
  void receive(WlDataOffer resource, String mimeType, Fd fd) {
    if (source.gone) {
      fd.close();
    } else {
      source.send(mimeType, fd);
    }
  }

  @override
  void finish(WlDataOffer resource) => _finish();

  @override
  void destroy(WlDataOffer resource) {
    if (!dropped || _finished) return;
    // Old programs have no other way to say they're done.
    if (resource.version < 3) return _finish();
    _finished = true;
    source.cancel();
  }

  void _finish() {
    if (!dropped || _finished) return;
    _finished = true;
    source.finished();
  }
}
