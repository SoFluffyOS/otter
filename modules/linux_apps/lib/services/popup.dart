part of 'compositor.dart';

/// A menu, list or tooltip a program opens over one of its windows: an
/// `xdg_popup`, placed by its positioner and kept inside the window, or an
/// X program's override-redirect window, where the program put it.
class LinuxPopup {
  LinuxPopup._(
    XdgPopup this._resource,
    XdgSurface this._xdg,
    this.surface,
    this.parent,
    this.window,
    this._rules,
  );

  LinuxPopup._x(this.surface, this.window, this._at)
    : _resource = null,
      _xdg = null,
      parent = window.surface,
      _rules = PopupRules();

  final XdgPopup? _resource;
  final XdgSurface? _xdg;

  /// Where an X popup sits in its window's surface, in points.
  ({double x, double y})? _at;

  /// The popup's own surface.
  final LinuxSurface surface;

  /// The surface it opens from: its window's, or another popup's.
  final LinuxSurface parent;

  /// The window it opens over.
  final LinuxWindow window;

  PopupRules _rules;
  Box _box = (x: 0, y: 0, width: 0, height: 0);

  /// Whether it takes the keyboard and closes on a click elsewhere, as a
  /// menu does.
  bool grabbed = false;

  /// Where its window's top-left sits, in the root window's geometry.
  ({int x, int y}) get _inRoot {
    final above = parent._popup?._inRoot ?? (x: 0, y: 0);
    return (x: above.x + _box.x, y: above.y + _box.y);
  }

  /// Where its surface's top-left sits in its window's surface, in points.
  double get x =>
      _at?.x ??
      (window.geometry?.x ?? 0) + _inRoot.x - (surface.geometry?.x ?? 0) * 1.0;

  /// See [x].
  double get y =>
      _at?.y ??
      (window.geometry?.y ?? 0) + _inRoot.y - (surface.geometry?.y ?? 0) * 1.0;

  /// Places the popup inside its window and tells the program.
  void _configure() {
    final resource = _resource, xdg = _xdg;
    if (resource == null || xdg == null) return;
    final root = window.surface;
    // Room for it in a window that draws itself larger than Otter's.
    final kept = window.keptSize;
    final asked = switch (window.size) {
      final size? when kept != null => (
        width: math.max(size.width, kept.width.round()),
        height: math.max(size.height, kept.height.round()),
      ),
      final size => size,
    };
    final width =
        asked?.width ?? root.geometry?.width ?? root.size?.width.round() ?? 0;
    final height =
        asked?.height ??
        root.geometry?.height ??
        root.size?.height.round() ??
        0;
    final from = parent._popup?._inRoot ?? (x: 0, y: 0);
    _box = placePopup(_rules, (
      x: -from.x,
      y: -from.y,
      width: width,
      height: height,
    ));
    resource.sendConfigure(_box.x, _box.y, _box.width, _box.height);
    xdg.sendConfigure(xdg.client.server.nextSerial());
    window._changed();
  }

  /// Closes it. An X program closes its own menus, on the click that
  /// lands outside them.
  void _dismiss() {
    if (_resource case final resource? when !resource.destroyed) {
      resource.sendPopupDone();
    }
  }
}

void _openPopup(
  XdgWmBase wmBase,
  LinuxSurface surface,
  XdgSurface xdg,
  XdgPopup id,
  XdgSurface? parentXdg,
  XdgPositioner positioner,
) {
  final rules = (positioner.handler! as _PositionerHandler).rules;
  if (!rules.complete) {
    wmBase.postError(
      XdgWmBaseError.invalidPositioner,
      'a positioner without a size or an anchor rectangle',
    );
    return;
  }
  final parent = switch (parentXdg?.handler) {
    final _XdgSurfaceHandler handler => handler.surface,
    _ => null,
  };
  final window = parent?._window ?? parent?._popup?.window;
  if (parent == null || window == null) {
    wmBase.postError(
      XdgWmBaseError.invalidPopupParent,
      'a popup needs a window or popup to open from',
    );
    return;
  }
  final popup = LinuxPopup._(id, xdg, surface, parent, window, rules.copy());
  surface._popup = popup;
  window._popups.add(popup);
  final compositor = surface._compositor;
  id
    ..handler = _PopupHandler(popup)
    ..onDestroy(() {
      surface
        .._popup = null
        .._onCommit = null;
      window._popups.remove(popup);
      compositor._seat.refocus();
      if (!window.closed) window._changed();
    });
  var configured = false;
  // The first commit, before any buffer, asks for the first configure.
  surface._onCommit = () {
    if (configured) return;
    configured = true;
    popup._configure();
  };
}

class _PopupHandler extends XdgPopupHandler {
  _PopupHandler(this.popup);
  final LinuxPopup popup;

  @override
  void grab(XdgPopup resource, WlSeat seat, int serial) {
    popup.grabbed = true;
    popup.surface._compositor._seat.refocus();
  }

  @override
  void reposition(XdgPopup resource, XdgPositioner positioner, int token) {
    popup._rules = (positioner.handler! as _PositionerHandler).rules.copy();
    resource.sendRepositioned(token);
    popup._configure();
  }
}
