part of 'compositor.dart';

/// Dragging on Xwayland's side, by XDND. X programs drag among themselves
/// without Otter, once their windows are where the pointer thinks they are;
/// this carries a drag between an X program and a Wayland one.
class _XDrags {
  _XDrags(this._xwm);
  final LinuxXwm _xwm;

  X11Connection get _x => _xwm._x;
  _XAtoms get _atoms => _xwm._atoms;
  _Seat get _seat => _xwm._compositor._seat;

  /// The most recent version of XDND, which this speaks.
  static const version = 5;

  /// What's dragged over an X program, or was dropped on it and is read.
  _XTarget? target;

  /// What an X program lets the person drag, until it's told the end.
  _XDragSource? source;

  /// Covers the X screen while an X program's drag is over anything but an
  /// X window, so the program speaks to it: Otter's side of the drag.
  int? _cover;
  bool _covering = false;

  void cover({required bool on}) {
    if (on == _covering || _x.isClosed) return;
    _covering = on;
    final cover = _cover ??= _makeCover();
    if (!on) return _x.unmapWindow(cover);
    final screen = _xwm._compositor.screen;
    _x
      ..configureWindow(
        cover,
        width: _xwm._pixels(screen.width),
        height: _xwm._pixels(screen.height),
        stackMode: X11Configure.above,
      )
      ..mapWindow(cover);
  }

  int _makeCover() {
    final id = _x.newId();
    _x
      ..createWindow(id, _xwm._root)
      ..setCards(id, _atoms.xdndAware, X11Atom.atom, [version]);
    return id;
  }

  /// A program took what's being dragged, `XdndSelection`: it starts a
  /// drag. Or the one that had it went away.
  void ownerChanged(int owner) {
    if (owner == _xwm._wm) return;
    final before = source;
    if (owner == X11Atom.none) {
      before?.drag.cancel();
      return;
    }
    if (before != null) return;
    final drag = _seat.startXDrag(this);
    if (drag == null) return;
    source = drag._source! as _XDragSource;
    // Its picture may have come first.
    for (final window in _xwm._windows.values) {
      if (window.dragIcon && window.mapped) showIcon(window);
    }
  }

  /// [window] is the picture an X program draws for its drag.
  void showIcon(_XWindow window) {
    final surface = window.surface;
    if (surface != null) source?.drag._showXIcon(window, surface);
  }

  /// A message of XDND's, for the cover or for the window manager as the
  /// source of a drag. False for any other message.
  bool message(X11Message event) {
    final type = event.u32(8);
    int data(int i) => event.u32(12 + i * 4);
    if (type == _atoms.xdndStatus) {
      target?.status(accepted: data(1) & 1 != 0, action: data(4));
    } else if (type == _atoms.xdndFinished) {
      target?.finished(taken: data(1) & 1 != 0);
    } else if (type == _atoms.xdndEnter) {
      unawaited(
        source?.entered(
          data(0),
          data(1) >> 24,
          list: data(1) & 1 != 0,
          first: [data(2), data(3), data(4)],
        ),
      );
    } else if (type == _atoms.xdndPosition) {
      source?.sendStatus();
    } else if (type == _atoms.xdndLeave) {
      source?.left();
    } else if (type == _atoms.xdndDrop) {
      source?.dropped();
    } else {
      return false;
    }
    return true;
  }

  int actionAtom(int action) => switch (action) {
    WlDataDeviceManagerDndAction.copy => _atoms.xdndActionCopy,
    WlDataDeviceManagerDndAction.move => _atoms.xdndActionMove,
    WlDataDeviceManagerDndAction.ask => _atoms.xdndActionAsk,
    _ => X11Atom.none,
  };
}

/// What a program lets the person drag, and hears about it.
abstract class _DragSource implements _Copy {
  /// What may be done with it, as [WlDataDeviceManagerDndAction] bits.
  int get dragActions;

  /// The program under it takes it as [type], or with null, doesn't.
  void targeted(String? type);

  /// What will be done with it.
  void chosen(int action);

  /// It was dropped on a program that takes it.
  void dropPerformed();

  /// The program that got it is done.
  void finished();
}

/// What an X program lets the person drag.
class _XDragSource implements _DragSource {
  _XDragSource(this._drags);
  final _XDrags _drags;
  late final LinuxDrag drag;

  /// The program's window that speaks for the drag, once it did.
  int? _window;

  /// The atoms its types go by, once the program told them.
  Map<String, int>? _targets;

  bool get ready => _targets != null;

  /// Whether the program dropped it here, and waits to hear the end.
  bool _dropped = false;
  bool _ended = false;

  // Moving would leave deleting to the program, which X programs do in
  // more than one way: Otter only copies out of them.
  @override
  int get dragActions => WlDataDeviceManagerDndAction.copy;

  @override
  List<String> get types => _targets?.keys.toList() ?? const [];

  @override
  bool get gone => _ended;

  /// `XdndEnter`: the program's drag is over the cover, with up to three
  /// types in the message or all of them in a [list].
  Future<void> entered(
    int window,
    int version, {
    required bool list,
    required List<int> first,
  }) async {
    _window = window;
    if (ready) return;
    final x = _drags._x;
    try {
      final atoms = list
          ? (await x.property(window, _drags._atoms.xdndTypeList)).cards
          : first.where((atom) => atom != X11Atom.none).toList();
      final names = await Future.wait(
        atoms.map(_drags._xwm._clipboard._nameOf),
      );
      _targets = {for (final (i, name) in names.indexed) name: atoms[i]};
    } on Object {
      return; // The program went away.
    }
    drag._sourceReady();
  }

  /// `XdndLeave`: let go of, if the person let go; else the drag went over
  /// an X window.
  void left() {
    if (drag.released) drag.cancel();
  }

  /// `XdndDrop`: the program lets go of it where Otter said it's taken.
  void dropped() {
    _dropped = true;
    drag._dropNow();
  }

  /// `XdndStatus`: whether the program under it takes it.
  void sendStatus() {
    final window = _window;
    if (window == null || _ended) return;
    final takes = drag._takes;
    _drags._x.sendClientMessage(window, _drags._atoms.xdndStatus, [
      _drags._cover!,
      // It's asked again wherever the pointer goes.
      (takes ? 1 : 0) | 2,
      0,
      0,
      takes ? _drags._atoms.xdndActionCopy : X11Atom.none,
    ]);
  }

  @override
  void targeted(String? type) => sendStatus();

  @override
  void chosen(int action) => sendStatus();

  @override
  void dropPerformed() {}

  @override
  void finished() => _end(taken: true);

  @override
  void cancel() => _end(taken: false);

  void _end({required bool taken}) {
    if (_ended) return;
    _ended = true;
    final window = _window;
    if (window != null && _dropped) {
      _drags._x.sendClientMessage(window, _drags._atoms.xdndFinished, [
        _drags._cover!,
        taken ? 1 : 0,
        taken ? _drags._atoms.xdndActionCopy : X11Atom.none,
      ]);
    }
    if (_drags.source == this) _drags.source = null;
    _drags.cover(on: false);
  }

  @override
  Future<Uint8List?> read(String type, {int limit = _dataLimit}) async {
    final target = _targets?[type];
    if (_ended || target == null) return null;
    try {
      final value = await _drags._xwm._clipboard._convert(
        target,
        selection: _drags._atoms.xdndSelection,
        limit: limit,
      );
      return value?.bytes;
    } on Object {
      return null; // The program, or the X server, went away.
    }
  }

  @override
  void send(String type, Fd fd) =>
      unawaited(read(type).then((bytes) => _writeTo(fd, bytes)));
}

/// An X window something is dragged over: the window manager speaks to it
/// for the program it comes from.
class _XTarget {
  _XTarget(this._drags, this.source, this.window);
  final _XDrags _drags;
  final _DragSource source;
  final _XWindow window;

  bool _accepted = false;
  bool _entered = false, _ended = false;

  /// Whether the window has yet to answer the last position; the one that
  /// follows waits here.
  bool _asked = false;
  (int, int)? _next;

  bool _dropping = false, _dropped = false;
  Timer? _patient;

  X11Connection get _x => _drags._x;
  _XAtoms get _atoms => _drags._atoms;

  void _send(int type, List<int> data) =>
      _x.sendClientMessage(window.id, type, [_drags._xwm._wm, ...data]);

  /// What's asked for: a copy, unless the program only moves it.
  int get _action => source.dragActions & WlDataDeviceManagerDndAction.copy != 0
      ? WlDataDeviceManagerDndAction.copy
      : source.dragActions & WlDataDeviceManagerDndAction.move != 0
      ? WlDataDeviceManagerDndAction.move
      : WlDataDeviceManagerDndAction.ask;

  Future<void> enter() async {
    final wm = _drags._xwm._wm;
    final List<int> types;
    try {
      types = await Future.wait(source.types.map(_x.internAtom));
    } on Object {
      return; // Xwayland went away.
    }
    if (_ended) return;
    _x
      ..setSelectionOwner(wm, _atoms.xdndSelection)
      ..setCards(wm, _atoms.xdndTypeList, X11Atom.atom, types);
    final version = math.min(window.dragVersion, _XDrags.version);
    _send(_atoms.xdndEnter, [
      version << 24 | (types.length > 3 ? 1 : 0),
      for (var i = 0; i < 3; i++) i < types.length ? types[i] : X11Atom.none,
    ]);
    _entered = true;
    _position();
  }

  /// It's at ([x], [y]) in the window, in the X screen's pixels.
  void move(double x, double y) {
    _next = (window.x + x.round(), window.y + y.round());
    _position();
  }

  void _position() {
    final next = _next;
    if (!_entered || _asked || next == null) return;
    _next = null;
    _asked = true;
    _send(_atoms.xdndPosition, [
      0,
      next.$1 << 16 | next.$2 & 0xffff,
      0,
      _drags.actionAtom(_action),
    ]);
  }

  /// The window answered where it is: `XdndStatus`.
  void status({required bool accepted, required int action}) {
    if (_ended || _dropped) return;
    _asked = false;
    if (accepted != _accepted) {
      _accepted = accepted;
      source
        ..targeted(accepted ? source.types.firstOrNull : null)
        ..chosen(accepted ? _action : WlDataDeviceManagerDndAction.none);
    }
    _position();
    if (_dropping && !_asked) _drop();
  }

  /// The person let go of it here.
  void drop() {
    _dropping = true;
    _patient = Timer(_patience, () => finished(taken: false));
    if (_entered && !_asked && _next == null) _drop();
  }

  void _drop() {
    if (!_accepted) return finished(taken: false);
    _dropped = true;
    source.dropPerformed();
    _send(_atoms.xdndDrop, [0, 0]);
  }

  /// The window is done with it: `XdndFinished`.
  void finished({required bool taken}) {
    if (_ended || !_dropping) return;
    if (!_dropped) return leave(cancelled: true);
    _end();
    taken || window.dragVersion < 5 ? source.finished() : source.cancel();
  }

  void leave({bool cancelled = false}) {
    if (_ended) return;
    if (_entered) _send(_atoms.xdndLeave, [0]);
    if (_accepted) source.targeted(null);
    _end();
    if (cancelled) source.cancel();
  }

  void _end() {
    _ended = true;
    _patient?.cancel();
    if (_drags.target == this) _drags.target = null;
  }
}
