part of 'compositor.dart';

/// Xwayland's X window manager: it hears of every X window that opens,
/// ties it to the Wayland surface Xwayland draws it in, and shows X
/// programs' windows as Otter windows and their menus as popups.
class LinuxXwm {
  LinuxXwm._(this._compositor, this._x, this._atoms, this._wm);

  /// Becomes the window manager of the X server at the other end of [x],
  /// for [compositor]'s windows.
  static Future<LinuxXwm> start(
    LinuxCompositor compositor,
    X11Connection x,
  ) async {
    final root = x.setup.root;
    final atoms = await _XAtoms.intern(x);
    if (await x.queryExtension('Composite') case final composite?) {
      await x.compositeVersion(composite.major);
      x.redirectSubwindows(composite.major, root);
    }
    x.selectInput(
      root,
      X11EventMask.substructureRedirect |
          X11EventMask.substructureNotify |
          X11EventMask.propertyChange,
    );
    // A window of its own names the window manager, as EWMH asks.
    final wm = x.newId();
    x
      ..createWindow(wm, root, x: -100, y: -100)
      ..setCards(root, atoms.netSupportingWmCheck, X11Atom.window, [wm])
      ..setCards(wm, atoms.netSupportingWmCheck, X11Atom.window, [wm])
      ..setText(wm, atoms.netWmName, atoms.utf8String, utf8.encode('Otter'))
      ..setCards(root, atoms.netSupported, X11Atom.atom, atoms.supported)
      ..setCards(root, atoms.netActiveWindow, X11Atom.window, [0])
      ..setSelectionOwner(wm, atoms.wmS0)
      ..setSelectionOwner(wm, atoms.netWmCmS0);
    final xwm = LinuxXwm._(compositor, x, atoms, wm);
    // XFixes tells when an X program copies, so its text reaches the
    // device's clipboard.
    if (await x.queryExtension('XFIXES') case final xfixes?) {
      await x.xfixesVersion(xfixes.major);
      x.selectSelectionInput(xfixes.major, wm, atoms.clipboard);
      xwm._xfixesEvent = xfixes.firstEvent;
    }
    compositor._xwm = xwm;
    xwm
      .._events = x.events.listen(xwm._event)
      .._errors = x.errors.listen((error) {
        // A window that went away between two requests is ordinary.
        if (error.code != X11ErrorCode.window) {
          compositor.log?.call(
            'X error ${error.code} in request ${error.major}',
          );
        }
      });
    unawaited(x.done.then((_) => xwm._lost()));
    compositor.log?.call('X window manager ready');
    return xwm;
  }

  final LinuxCompositor _compositor;
  final X11Connection _x;
  final _XAtoms _atoms;
  final int _wm;
  StreamSubscription<X11Message>? _events;
  StreamSubscription<X11Error>? _errors;

  final _windows = <int, _XWindow>{};

  /// Surfaces Xwayland made, by the serial it gave each.
  final _surfaces = <int, LinuxSurface>{};

  /// The X window that last had the focus.
  _XWindow? _focused;

  /// XFixes' first event code, once the server has it.
  int? _xfixesEvent;

  /// Whether an X program's copy is being read: the window manager
  /// doesn't take the clipboard from it meanwhile.
  bool _reading = false;

  int get _root => _x.setup.root;

  /// Stops managing X windows; their Otter windows close.
  Future<void> close() async {
    for (final window in _windows.values.toList()) {
      _hide(window);
    }
    _windows.clear();
    await _events?.cancel();
    await _errors?.cancel();
    await _x.close();
    if (_compositor._xwm == this) _compositor._xwm = null;
  }

  void _lost() {
    for (final window in _windows.values.toList()) {
      _hide(window);
    }
    _windows.clear();
    if (_compositor._xwm == this) _compositor._xwm = null;
  }

  void _event(X11Message event) {
    switch (event.code) {
      case X11Event.createNotify:
        final id = event.u32(8);
        if (event.u32(4) != _root || id == _wm) return;
        final window = _XWindow(
          this,
          id,
          overrideRedirect: event.u8(22) != 0,
          x: event.i16(12),
          y: event.i16(14),
          width: event.u16(16),
          height: event.u16(18),
        );
        _windows[id] = window;
        _x.selectInput(
          id,
          X11EventMask.propertyChange | X11EventMask.focusChange,
        );
        unawaited(window._readAll());
      case X11Event.destroyNotify:
        if (_windows.remove(event.u32(8)) case final window?) {
          _hide(window);
          if (_focused == window) _focused = null;
        }
      case X11Event.mapRequest:
        if (_windows[event.u32(8)] case final window?) {
          unawaited(window._readAll().then((_) => _map(window)));
        }
      case X11Event.mapNotify:
        if (_windows[event.u32(8)] case final window?) {
          window
            ..mapped = true
            ..overrideRedirect = event.u8(12) != 0;
          _show(window);
        }
      case X11Event.unmapNotify:
        if (_windows[event.u32(8)] case final window?) {
          window.mapped = false;
          _hide(window);
          // Xwayland makes a new surface the next time it maps.
          window
            ..serial = null
            ..surface = null;
          if (!window.overrideRedirect) {
            _x.setCards(window.id, _atoms.wmState, _atoms.wmState, [0, 0]);
          }
        }
      case X11Event.configureRequest:
        _configureRequest(event);
      case X11Event.configureNotify:
        if (_windows[event.u32(8)] case final window?) {
          window
            ..x = event.i16(16)
            ..y = event.i16(18)
            ..width = event.u16(20)
            ..height = event.u16(22)
            ..overrideRedirect = event.u8(26) != 0;
          window._placePopup();
        }
      case X11Event.propertyNotify:
        if (_windows[event.u32(4)] case final window?) {
          unawaited(window._read(event.u32(8)));
        }
      case X11Event.clientMessage:
        _clientMessage(event);
      case X11Event.selectionRequest:
        unawaited(_selectionRequest(event));
      case X11Event.selectionNotify:
        if (event.u32(8) == _wm) unawaited(_copied(event.u32(20)));
      case final code when code == _xfixesEvent:
        _ownerChanged(event);
      case X11Event.focusIn:
        // Programs that take the focus themselves are told who has it.
        if (_windows[event.u32(4)] case final window?) {
          if (event.u8(8) != 1 /* NotifyGrab */ ) _focused = window;
        }
    }
  }

  /// An X program took the clipboard: its text is read, as UTF-8.
  void _ownerChanged(X11Message event) {
    final owner = event.u32(8), selection = event.u32(12);
    if (selection != _atoms.clipboard || owner == 0 || owner == _wm) return;
    if (_compositor.clipboard == null) return;
    _reading = true;
    _x.convertSelection(
      _wm,
      _atoms.clipboard,
      _atoms.utf8String,
      _atoms.otterSelection,
    );
  }

  /// The copy arrived in [property] of the window manager's window, or
  /// none came.
  Future<void> _copied(int property) async {
    try {
      if (property == X11Atom.none) return;
      final value = await _x.property(_wm, property, delete: true);
      // Text sent in parts (INCR) is more than a clipboard needs.
      if (!value.isSet || value.type == _atoms.incr) return;
      await _compositor._selection.copiedText(
        value.text(utf8Type: _atoms.utf8String),
      );
    } on Object {
      // The program went away.
    } finally {
      _reading = false;
    }
  }

  /// Takes the clipboard, so X programs paste the device's: done when an
  /// X window gets the focus, as the device's clipboard may have changed.
  void _ownClipboard() {
    if (_reading || _compositor.clipboard == null) return;
    _x.setSelectionOwner(_wm, _atoms.clipboard);
  }

  /// The most text sent in one property: a request's limit without
  /// BIG-REQUESTS is 256 KiB.
  static const _sendLimit = 250 * 1024;

  /// An X program pastes: it gets the device's clipboard as text.
  Future<void> _selectionRequest(X11Message event) async {
    final time = event.u32(4), requestor = event.u32(12);
    final selection = event.u32(16), target = event.u32(20);
    // Old programs name no property: the target is used.
    final property = event.u32(24) == X11Atom.none ? target : event.u32(24);
    void answer(int given) =>
        _x.selectionNotify(requestor, selection, target, given, time: time);
    final atoms = _atoms;
    if (selection != atoms.clipboard) return answer(X11Atom.none);
    if (target == atoms.targets) {
      _x.setCards(requestor, property, X11Atom.atom, [
        atoms.targets,
        atoms.utf8String,
        X11Atom.string,
        atoms.text,
      ]);
      return answer(property);
    }
    final utf8Wanted = target == atoms.utf8String || target == atoms.text;
    if (!utf8Wanted && target != X11Atom.string) return answer(X11Atom.none);
    String? text;
    try {
      text = await _compositor.clipboard?.readText();
    } on Object {
      text = null;
    }
    if (text == null) return answer(X11Atom.none);
    final bytes = utf8Wanted
        ? utf8.encode(text)
        : latin1.encode(
            String.fromCharCodes(text.runes.map((c) => c < 256 ? c : 0x3f)),
          );
    if (bytes.length > _sendLimit) return answer(X11Atom.none);
    _x.setText(
      requestor,
      property,
      utf8Wanted ? atoms.utf8String : X11Atom.string,
      bytes,
    );
    answer(property);
  }

  void _map(_XWindow window) {
    if (!_windows.containsKey(window.id)) return;
    _x
      ..setCards(window.id, _atoms.wmState, _atoms.wmState, [1, 0])
      ..mapWindow(window.id);
  }

  /// Lets a window that isn't showing yet, or a menu, size and place
  /// itself. A window Otter shows stays where and as big as its Otter
  /// window, and the program is told so (ICCCM 4.1.5).
  void _configureRequest(X11Message event) {
    final id = event.u32(8);
    final mask = event.u16(26);
    final window = _windows[id];
    final managed = window?.window != null;
    final size = window?.window?.size;
    if (window != null && size != null) {
      _x
        ..configureWindow(id, width: size.width, height: size.height)
        ..configureNotify(
          id,
          x: window.x,
          y: window.y,
          width: size.width,
          height: size.height,
        );
      return;
    }
    _x.configureWindow(
      id,
      x: !managed && mask & X11Configure.x != 0 ? event.i16(16) : null,
      y: !managed && mask & X11Configure.y != 0 ? event.i16(18) : null,
      width: mask & X11Configure.width != 0 ? event.u16(20) : null,
      height: mask & X11Configure.height != 0 ? event.u16(22) : null,
      border: mask & X11Configure.border != 0 ? 0 : null,
    );
  }

  void _clientMessage(X11Message event) {
    final window = _windows[event.u32(4)];
    if (window == null) return;
    final type = event.u32(8);
    int data(int i) => event.u32(12 + i * 4);
    if (type == _atoms.wlSurfaceSerial) {
      window.serial = data(0) | data(1) << 32;
      _associate(window);
    } else if (type == _atoms.netWmState) {
      final action = data(0);
      final wanted = {data(1), data(2)};
      if (wanted.contains(_atoms.netWmStateMaximizedHorz) ||
          wanted.contains(_atoms.netWmStateMaximizedVert) ||
          wanted.contains(_atoms.netWmStateFullscreen)) {
        final linux = window.window;
        final maximized = switch (action) {
          0 => false,
          1 => true,
          _ => !(linux?.maximized ?? false),
        };
        linux?.onRequest?.call(LinuxWindowMaximize(maximized: maximized));
      }
    } else if (type == _atoms.netWmMoveResize) {
      // The program's own title bar or edge was pressed. Data 0 and 1 say
      // where, which Otter knows from the pointer that is down.
      final request = _moveOrResize(data(2));
      if (request != null) window.window?.onRequest?.call(request);
    } else if (type == _atoms.netActiveWindow) {
      // A program asked to bring its window forward; Otter's own focus
      // rules decide, so only a window already showing comes up.
      if (window.window case final linux?) {
        linux.onRequest?.call(const LinuxWindowActivate());
      }
    } else if (type == _atoms.wmChangeState && data(0) == 3) {
      window.window?.onRequest?.call(const LinuxWindowMinimize());
    }
  }

  /// What `_NET_WM_MOVERESIZE` asks with [direction]: the corners and edges
  /// clockwise from the top left, then a move. By keyboard, or to stop, is
  /// nothing Otter does.
  static LinuxWindowRequest? _moveOrResize(int direction) =>
      switch (direction) {
        0 => const LinuxWindowResize(-1, -1),
        1 => const LinuxWindowResize(0, -1),
        2 => const LinuxWindowResize(1, -1),
        3 => const LinuxWindowResize(1, 0),
        4 => const LinuxWindowResize(1, 1),
        5 => const LinuxWindowResize(0, 1),
        6 => const LinuxWindowResize(-1, 1),
        7 => const LinuxWindowResize(-1, 0),
        8 => const LinuxWindowMove(),
        _ => null,
      };

  /// Xwayland gave a surface [serial], at its commit.
  void _surfaceSerial(int serial, LinuxSurface surface) {
    _surfaces[serial] = surface;
    surface._resource.onDestroy(() {
      if (_surfaces[serial] == surface) _surfaces.remove(serial);
      for (final window in _windows.values) {
        if (window.surface == surface) {
          _hide(window);
          window.surface = null;
        }
      }
    });
    for (final window in _windows.values) {
      if (window.serial == serial) _associate(window);
    }
  }

  void _associate(_XWindow window) {
    final serial = window.serial;
    if (serial == null || window.surface != null) return;
    final surface = _surfaces.remove(serial);
    if (surface == null) return;
    window.surface = surface;
    _show(window);
  }

  /// Shows a mapped window that has its surface: an Otter window, or a
  /// popup over the X window it belongs to.
  void _show(_XWindow window) {
    final surface = window.surface;
    if (!window.mapped ||
        surface == null ||
        window.window != null ||
        window.popup != null) {
      return;
    }
    if (window.overrideRedirect) {
      final owner = _ownerOf(window);
      final linux = owner?.window;
      if (owner == null || linux == null) {
        _compositor.log?.call('X menu without a window');
        return;
      }
      final popup = LinuxPopup._x(surface, linux, (
        x: (window.x - owner.x).toDouble(),
        y: (window.y - owner.y).toDouble(),
      ));
      surface._popup = popup;
      linux._popups.add(popup);
      window.popup = popup;
      linux._changed();
      return;
    }
    final linux = LinuxWindow._x(_compositor, window, surface)
      .._configured = true
      ..textField = window.textField
      ..title = window.title
      ..appId = window.appId
      ..parent = _windows[window.transientFor]?.window
      ..modal = window.modal
      ..minSize = window.minSize
      ..maxSize = window.maxSize;
    surface._window = linux;
    window.window = linux;
    _compositor._addWindow(linux);
  }

  /// The X window a menu opens over: the one it's for, else the one with
  /// the focus.
  _XWindow? _ownerOf(_XWindow popup) {
    bool shown(_XWindow? window) =>
        window != null && window != popup && window.window != null;
    final transient = _windows[popup.transientFor];
    if (shown(transient)) return transient;
    if (shown(_focused)) return _focused;
    for (final window in _windows.values.toList().reversed) {
      if (shown(window)) return window;
    }
    return null;
  }

  void _hide(_XWindow window) {
    if (window.popup case final popup?) {
      window.popup = null;
      popup.surface._popup = null;
      final owner = popup.window;
      owner._popups.remove(popup);
      if (!owner.closed) owner._changed();
    }
    if (window.window case final linux?) {
      window.window = null;
      // Menus open over it close with it.
      for (final popup in linux._popups.toList()) {
        popup.surface._popup = null;
        for (final other in _windows.values) {
          if (other.popup == popup) other.popup = null;
        }
      }
      linux._popups.clear();
      linux._gone = true;
      if (linux.surface._window == linux) linux.surface._window = null;
      _compositor._removeWindow(linux);
    }
  }
}

/// An X window the window manager knows.
class _XWindow {
  _XWindow(
    this.xwm,
    this.id, {
    required this.overrideRedirect,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final LinuxXwm xwm;
  final int id;
  bool overrideRedirect;
  int x, y, width, height;
  bool mapped = false;

  /// The serial Xwayland gave the window's surface, and the surface.
  int? serial;
  LinuxSurface? surface;

  /// Its Otter window, or its popup when it's a menu.
  LinuxWindow? window;
  LinuxPopup? popup;

  String title = '';
  String appId = '';
  int transientFor = 0;

  /// Whether the program takes keys, by ICCCM's input hint or its asking
  /// to be told it has the focus.
  bool acceptsInput = true;

  /// X can't say where text goes: a window that takes keys gets the
  /// keyboard on a tap.
  LinuxTextField? get textField =>
      acceptsInput || protocols.contains(_atoms.wmTakeFocus)
      ? LinuxTextField.keys
      : null;
  bool modal = false;
  final protocols = <int>{};
  ({int width, int height}) minSize = (width: 0, height: 0);
  ({int width, int height}) maxSize = (width: 0, height: 0);

  X11Connection get _x => xwm._x;
  _XAtoms get _atoms => xwm._atoms;

  Future<void> _readAll() async {
    await Future.wait([
      for (final property in [
        _atoms.netWmName,
        X11Atom.wmName,
        X11Atom.wmClass,
        X11Atom.wmTransientFor,
        X11Atom.wmNormalHints,
        X11Atom.wmHints,
        _atoms.wmProtocols,
        _atoms.netWmState,
      ])
        _read(property),
    ]);
  }

  /// Reads [property] again, after the program changed it.
  Future<void> _read(int property) async {
    final X11Property value;
    try {
      value = await _x.property(id, property);
    } on Object {
      return; // The window went away.
    }
    final atoms = _atoms;
    if (property == atoms.netWmName) {
      if (value.isSet) title = value.text(utf8Type: atoms.utf8String);
    } else if (property == X11Atom.wmName) {
      // _NET_WM_NAME wins when the program sets both.
      if (value.isSet && title.isEmpty) {
        title = value.text(utf8Type: atoms.utf8String);
      }
    } else if (property == X11Atom.wmClass) {
      final parts = value.strings;
      if (parts.isNotEmpty) appId = parts.last;
    } else if (property == X11Atom.wmTransientFor) {
      final cards = value.cards;
      transientFor = cards.isEmpty ? 0 : cards.first;
    } else if (property == X11Atom.wmNormalHints) {
      final hints = value.cards;
      if (hints.length >= 9) {
        final flags = hints[0];
        minSize = flags & 16 != 0
            ? (width: hints[5], height: hints[6])
            : (width: 0, height: 0);
        maxSize = flags & 32 != 0
            ? (width: hints[7], height: hints[8])
            : (width: 0, height: 0);
      }
    } else if (property == X11Atom.wmHints) {
      // Without the input hint, a program takes the keyboard.
      final hints = value.cards;
      acceptsInput = hints.length < 2 || hints[0] & 1 == 0 || hints[1] != 0;
    } else if (property == atoms.wmProtocols) {
      protocols
        ..clear()
        ..addAll(value.cards);
    } else if (property == atoms.netWmState) {
      modal = value.cards.contains(atoms.netWmStateModal);
    } else {
      return;
    }
    _update();
  }

  /// Tells its Otter window what changed.
  void _update() {
    final linux = window;
    if (linux == null || linux.closed) return;
    linux
      ..title = title
      ..appId = appId
      ..parent = xwm._windows[transientFor]?.window
      ..modal = modal
      ..minSize = minSize
      ..maxSize = maxSize
      ..textField = textField
      .._changed();
  }

  /// Keeps a menu where the program put it, as it moves.
  void _placePopup() {
    final shown = popup;
    if (shown == null) return;
    final owner = xwm._windows.values
        .where((w) => w.window == shown.window)
        .firstOrNull;
    if (owner == null) return;
    shown._at = (x: (x - owner.x).toDouble(), y: (y - owner.y).toDouble());
    shown.window._changed();
  }

  void close() {
    if (protocols.contains(_atoms.wmDeleteWindow)) {
      _x.sendClientMessage(id, _atoms.wmProtocols, [_atoms.wmDeleteWindow, 0]);
    } else {
      kill();
    }
  }

  void kill() => _x.killClient(id);

  void moveTo(int x, int y) {
    if (x == this.x && y == this.y) return;
    _x.configureWindow(id, x: x, y: y);
  }

  void configure(
    ({int width, int height})? size, {
    required bool maximized,
    required bool activated,
  }) {
    if (size != null && size.width > 0 && size.height > 0) {
      _x.configureWindow(id, width: size.width, height: size.height);
    }
    _x.setCards(id, _atoms.netWmState, X11Atom.atom, [
      if (modal) _atoms.netWmStateModal,
      if (maximized) ...[
        _atoms.netWmStateMaximizedVert,
        _atoms.netWmStateMaximizedHorz,
      ],
      if (activated) _atoms.netWmStateFocused,
    ]);
    if (activated) {
      _x.configureWindow(id, stackMode: X11Configure.above);
      _x.setCards(xwm._root, _atoms.netActiveWindow, X11Atom.window, [id]);
    }
  }

  void focus() {
    if (protocols.contains(_atoms.wmTakeFocus)) {
      _x.sendClientMessage(id, _atoms.wmProtocols, [_atoms.wmTakeFocus, 0]);
    }
    // A program that takes no keys is never given the focus (ICCCM 4.1.7).
    if (acceptsInput) _x.setInputFocus(id);
    xwm
      .._focused = this
      .._ownClipboard();
  }
}

/// The atoms the window manager uses, by name.
class _XAtoms {
  _XAtoms(this._ids);

  static const _names = [
    'WM_PROTOCOLS',
    'WM_DELETE_WINDOW',
    'WM_TAKE_FOCUS',
    'WM_STATE',
    'WM_CHANGE_STATE',
    'WM_S0',
    'WL_SURFACE_SERIAL',
    'UTF8_STRING',
    '_NET_WM_NAME',
    '_NET_SUPPORTED',
    '_NET_SUPPORTING_WM_CHECK',
    '_NET_ACTIVE_WINDOW',
    '_NET_WM_CM_S0',
    '_NET_WM_MOVERESIZE',
    '_NET_WM_STATE',
    '_NET_WM_STATE_MODAL',
    '_NET_WM_STATE_MAXIMIZED_VERT',
    '_NET_WM_STATE_MAXIMIZED_HORZ',
    '_NET_WM_STATE_FULLSCREEN',
    '_NET_WM_STATE_FOCUSED',
    'CLIPBOARD',
    'TARGETS',
    'TEXT',
    'INCR',
    '_OTTER_SELECTION',
  ];

  static Future<_XAtoms> intern(X11Connection x) async =>
      _XAtoms(await Future.wait(_names.map(x.internAtom)));

  final List<int> _ids;
  int _of(String name) => _ids[_names.indexOf(name)];

  int get wmProtocols => _of('WM_PROTOCOLS');
  int get wmDeleteWindow => _of('WM_DELETE_WINDOW');
  int get wmTakeFocus => _of('WM_TAKE_FOCUS');
  int get wmState => _of('WM_STATE');
  int get wmChangeState => _of('WM_CHANGE_STATE');
  int get wmS0 => _of('WM_S0');
  int get wlSurfaceSerial => _of('WL_SURFACE_SERIAL');
  int get utf8String => _of('UTF8_STRING');
  int get netWmName => _of('_NET_WM_NAME');
  int get netSupported => _of('_NET_SUPPORTED');
  int get netSupportingWmCheck => _of('_NET_SUPPORTING_WM_CHECK');
  int get netActiveWindow => _of('_NET_ACTIVE_WINDOW');
  int get netWmCmS0 => _of('_NET_WM_CM_S0');
  int get netWmMoveResize => _of('_NET_WM_MOVERESIZE');
  int get netWmState => _of('_NET_WM_STATE');
  int get netWmStateModal => _of('_NET_WM_STATE_MODAL');
  int get netWmStateMaximizedVert => _of('_NET_WM_STATE_MAXIMIZED_VERT');
  int get netWmStateMaximizedHorz => _of('_NET_WM_STATE_MAXIMIZED_HORZ');
  int get netWmStateFullscreen => _of('_NET_WM_STATE_FULLSCREEN');
  int get netWmStateFocused => _of('_NET_WM_STATE_FOCUSED');
  int get clipboard => _of('CLIPBOARD');
  int get targets => _of('TARGETS');
  int get text => _of('TEXT');
  int get incr => _of('INCR');
  int get otterSelection => _of('_OTTER_SELECTION');

  /// What the window manager supports, for `_NET_SUPPORTED`.
  List<int> get supported => [
    netWmName,
    netSupportingWmCheck,
    netActiveWindow,
    netWmMoveResize,
    netWmState,
    netWmStateModal,
    netWmStateMaximizedVert,
    netWmStateMaximizedHorz,
    netWmStateFullscreen,
    netWmStateFocused,
  ];
}

/// Ties Xwayland's surfaces to X windows: `xwayland_shell_v1`.
class _XwaylandShellHandler extends XwaylandShellV1Handler {
  _XwaylandShellHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void getXwaylandSurface(
    XwaylandShellV1 resource,
    XwaylandSurfaceV1 id,
    WlSurface surface,
  ) {
    final state = _surfaceOf(surface);
    if (state._role != null && state._role != 'xwayland') {
      resource.postError(
        XwaylandShellV1Error.role,
        'the surface already has another role',
      );
      return;
    }
    state._role = 'xwayland';
    id.handler = _XwaylandSurfaceHandler(compositor, state);
  }
}

class _XwaylandSurfaceHandler extends XwaylandSurfaceV1Handler {
  _XwaylandSurfaceHandler(this.compositor, this.surface);
  final LinuxCompositor compositor;
  final LinuxSurface surface;
  bool _associated = false;

  @override
  void setSerial(XwaylandSurfaceV1 resource, int serialLo, int serialHi) {
    if (_associated) {
      resource.postError(
        XwaylandSurfaceV1Error.alreadyAssociated,
        'the surface already has a serial',
      );
      return;
    }
    final serial = serialLo | serialHi << 32;
    if (serial == 0) {
      resource.postError(XwaylandSurfaceV1Error.invalidSerial, 'a serial of 0');
      return;
    }
    _associated = true;
    // The serial takes effect at the surface's next commit.
    final before = surface._onCommit;
    surface._onCommit = () {
      surface._onCommit = before;
      before?.call();
      compositor._xwm?._surfaceSerial(serial, surface);
    };
  }
}

/// Logical sizes of outputs, in points, which Xwayland makes its screen.
class _XdgOutputManagerHandler extends ZxdgOutputManagerV1Handler {
  _XdgOutputManagerHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void getXdgOutput(
    ZxdgOutputManagerV1 resource,
    ZxdgOutputV1 id,
    WlOutput output,
  ) {
    compositor._xdgOutputs.add(id);
    id.onDestroy(() => compositor._xdgOutputs.remove(id));
    compositor._sendXdgOutput(id, output);
  }
}
