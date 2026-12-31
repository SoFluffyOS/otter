part of 'compositor.dart';

/// Something a program lets the person drag out of [window], until it's
/// dropped or let go. The pointer or finger that started it moves it: the
/// programs it passes over hear of the drag and not of the pointer.
class LinuxDrag extends ChangeNotifier {
  LinuxDrag._(
    this._seat,
    this._source,
    this._client, {
    required this.window,
    required this.finger,
    required this.icon,
  });

  final _Seat _seat;

  /// What's dragged; null for a drag only its own program knows about.
  final _Source? _source;
  final Client _client;

  /// The window it started in.
  final LinuxWindow window;

  /// The finger it started with, or null for the pointer.
  final int? finger;

  /// The picture the program draws at the pointer's tip, if any.
  final LinuxSurface? icon;

  /// Where the picture's top-left is from the pointer's tip.
  ({int x, int y}) get iconOffset => _iconOffset;
  ({int x, int y}) _iconOffset = (x: 0, y: 0);

  /// Whether it was dropped or let go.
  bool get ended => _ended;
  bool _ended = false;

  /// The surface it's over, and what its program was offered there.
  LinuxSurface? _over;
  var _offers = <_DragOffer>[];

  List<WlDataDevice> get _devices {
    final client = _over?._resource.client;
    if (client == null || client.closed) return const [];
    return _seat.compositor._selection._devices[client] ?? const [];
  }

  /// It's over [window] at ([x], [y]) in its pixels, or over no program's
  /// window.
  void move(LinuxWindow? window, double x, double y) {
    if (_ended) return;
    final hit = window == null || window.closed ? null : window._hit(x, y);
    if (hit == null) return _leave();
    final (surface, sx, sy) = hit;
    if (surface == _over) {
      final time = _seat._time;
      for (final device in _devices) {
        device.sendMotion(time, sx, sy);
      }
      return;
    }
    _leave();
    // A drag without data is its own program's business.
    if (_source == null && surface._resource.client != _client) return;
    _over = surface;
    for (final device in _devices) {
      final offer = _source == null ? null : _offer(device, _source);
      device.sendEnter(_seat._serial, surface._resource, sx, sy, offer);
    }
  }

  WlDataOffer _offer(WlDataDevice device, _Source source) {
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
    for (final device in _devices) {
      device.sendLeave();
    }
    _over = null;
    _offers = [];
  }

  /// The pointer or finger let go of it: the program under it gets it, if
  /// it takes it.
  void drop() {
    if (_ended) return;
    final source = _source;
    final taken = _offers.where((offer) => offer.takes).firstOrNull;
    if (_over == null || (source != null && taken == null)) return cancel();
    if (source != null && source.resource.version >= 3) {
      source.resource.sendDndDropPerformed();
    }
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
    _ended = true;
    if (_seat._drag == this) _seat._drag = null;
    notifyListeners();
  }

  void _shiftIcon(int dx, int dy) {
    _iconOffset = (x: _iconOffset.x + dx, y: _iconOffset.y + dy);
    notifyListeners();
  }
}

/// What's dragged, as offered to the program it's over.
class _DragOffer extends WlDataOfferHandler {
  _DragOffer(this.drag, this.source, this.resource);
  final LinuxDrag drag;
  final _Source source;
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
    if (!source.gone) source.resource.sendTarget(mimeType);
  }

  @override
  void setActions(WlDataOffer resource, int dndActions, int preferredAction) {
    _actions = dndActions;
    _preferred = preferredAction;
    final action = _chosen;
    if (action == _action || source.gone) return;
    _action = action;
    if (resource.version >= 3) resource.sendAction(action);
    if (source.resource.version >= 3) source.resource.sendAction(action);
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
    if (!source.gone && source.resource.version >= 3) {
      source.resource.sendDndFinished();
    }
  }
}
