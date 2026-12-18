part of 'compositor.dart';

/// A surface: the picture a program last committed to it, and the
/// subsurfaces it placed below or above it.
class LinuxSurface extends ChangeNotifier {
  LinuxSurface._(this._compositor, this._resource);

  final LinuxCompositor _compositor;
  final WlSurface _resource;

  /// The last picture committed, or null before the first or after the
  /// program took it away.
  LinuxFrame? frame;

  /// How many pictures have been committed.
  int frames = 0;

  /// Where a subsurface sits on its parent, in the parent's pixels.
  int x = 0, y = 0;

  /// The surface this one sits on, for a subsurface.
  LinuxSurface? get parent => _sub?.parent;

  /// This surface among its subsurfaces, bottom first.
  late List<LinuxSurface> _stack = [this];

  /// The subsurfaces drawn under this one, bottom first.
  List<LinuxSurface> get below => _stack.sublist(0, _stack.indexOf(this));

  /// The subsurfaces drawn over this one, bottom first.
  List<LinuxSurface> get above => _stack.sublist(_stack.indexOf(this) + 1);

  /// The role the program gave it: a toplevel's or a subsurface's.
  String? _role;
  _Subsurface? _sub;
  LinuxWindow? _window;

  /// Runs on each commit, before anything is applied, for the role.
  void Function()? _onCommit;

  /// The window geometry set since the last commit, applied by it.
  ({int x, int y, int width, int height})? _pendingGeometry;

  // What the next commit applies.
  WlBuffer? _buffer;
  bool _attached = false;
  final _callbacks = <WlCallback>[];
  bool _inputSet = false;
  _Region? _pendingInput;
  List<LinuxSurface>? _pendingStack;

  /// Where the pointer counts as on this surface; null for everywhere.
  _Region? _input;

  /// What a synchronized subsurface committed, waiting for its parent.
  _State? _cached;

  /// Whether commits wait for the parent's: a subsurface in sync mode, or
  /// one on such a subsurface.
  bool get _synced {
    final sub = _sub;
    return sub != null && (sub.sync || sub.parent._synced);
  }

  void _commit() {
    _onCommit?.call();
    if (_pendingGeometry case final geometry?) {
      _pendingGeometry = null;
      _window?.geometry = geometry;
    }
    var state = _State();
    if (_attached) {
      state.attached = true;
      final buffer = _buffer;
      // The picture is copied now, so the buffer goes straight back.
      if (buffer != null && !buffer.destroyed) {
        if (Shm.of(buffer) case final shm?) {
          state.frame = (
            width: shm.width,
            height: shm.height,
            format: shm.format,
            pixels: shm.read(),
          );
        }
        buffer.sendRelease();
      }
    }
    _buffer = null;
    _attached = false;
    if (_inputSet) {
      state
        ..inputSet = true
        ..input = _pendingInput;
      _inputSet = false;
    }
    state.callbacks.addAll(_callbacks);
    _callbacks.clear();
    if (_synced) {
      _cached = (_cached ?? _State())..merge(state);
      return;
    }
    if (_cached case final cached?) {
      _cached = null;
      state = cached..merge(state);
    }
    _apply(state);
  }

  void _apply(_State state) {
    if (state.attached) {
      frame = state.frame;
      if (frame case final frame?) {
        frames += 1;
        if (frames == 1 && _window != null) {
          _compositor.log?.call(
            'first picture, ${frame.width}x${frame.height}',
          );
        }
      }
    }
    if (state.inputSet) {
      _input = state.input;
    }
    if (_pendingStack case final stack?) {
      _stack = stack;
      _pendingStack = null;
    }
    for (final child in _stack) {
      final sub = child._sub;
      if (child == this || sub == null) {
        continue;
      }
      if (sub.pendingPosition case (final x, final y)) {
        child
          ..x = x
          ..y = y;
        sub.pendingPosition = null;
      }
      if (child._cached case final cached? when child._synced) {
        child._cached = null;
        child._apply(cached);
      }
    }
    notifyListeners();
    _window?._changed();
    final callbacks = state.callbacks;
    if (callbacks.isEmpty) {
      return;
    }
    _compositor.nextFrame(() {
      final time = DateTime.now().millisecondsSinceEpoch & 0xffffffff;
      for (final callback in callbacks) {
        if (!callback.destroyed) {
          callback
            ..sendDone(time)
            ..destroy();
        }
      }
    });
  }

  /// The surface at ([x], [y]) in this one's pixels, topmost first, and
  /// the point in that surface's pixels.
  (LinuxSurface, double, double)? _at(double x, double y) {
    for (final surface in _stack.reversed) {
      if (surface != this) {
        if (surface._at(x - surface.x, y - surface.y) case final hit?) {
          return hit;
        }
        continue;
      }
      final picture = frame;
      if (picture != null &&
          x >= 0 &&
          y >= 0 &&
          x < picture.width &&
          y < picture.height &&
          (_input?.contains(x, y) ?? true)) {
        return (this, x, y);
      }
    }
    return null;
  }

  /// The stack the next commit applies, started from the current one.
  List<LinuxSurface> get _nextStack => _pendingStack ??= [..._stack];

  void _addChild(LinuxSurface child) {
    // A new subsurface goes on top, at once and in the next stack.
    _stack.add(child);
    _pendingStack?.add(child);
  }

  void _removeChild(LinuxSurface child) {
    _stack.remove(child);
    _pendingStack?.remove(child);
    notifyListeners();
  }

  void _destroyed() {
    _compositor._seat.forgetSurface(this);
    _sub?.detach();
    for (final child in [..._stack]) {
      if (child != this) {
        child._sub?.detach();
      }
    }
    dispose();
  }
}

/// A commit's worth of surface state.
class _State {
  bool attached = false;
  LinuxFrame? frame;
  bool inputSet = false;
  _Region? input;
  final callbacks = <WlCallback>[];

  /// Adds a later commit's state on top of this one.
  void merge(_State later) {
    if (later.attached) {
      attached = true;
      frame = later.frame;
    }
    if (later.inputSet) {
      inputSet = true;
      input = later.input;
    }
    callbacks.addAll(later.callbacks);
  }
}

/// A region as `wl_region` builds it: rectangles added or taken away in
/// turn.
class _Region {
  _Region([Iterable<(bool, int, int, int, int)> parts = const []])
    : _parts = [...parts];

  final List<(bool, int, int, int, int)> _parts;

  bool contains(double x, double y) {
    var inside = false;
    for (final (add, left, top, width, height) in _parts) {
      if (x >= left && x < left + width && y >= top && y < top + height) {
        inside = add;
      }
    }
    return inside;
  }
}

class _RegionHandler extends WlRegionHandler {
  final region = _Region();

  @override
  void add(WlRegion resource, int x, int y, int width, int height) =>
      region._parts.add((true, x, y, width, height));

  @override
  void subtract(WlRegion resource, int x, int y, int width, int height) =>
      region._parts.add((false, x, y, width, height));
}

class _SurfaceHandler extends WlSurfaceHandler {
  _SurfaceHandler(this.surface);
  final LinuxSurface surface;

  @override
  void attach(WlSurface resource, WlBuffer? buffer, int x, int y) {
    surface
      .._buffer = buffer
      .._attached = true;
  }

  @override
  void frame(WlSurface resource, WlCallback callback) {
    surface._callbacks.add(callback);
  }

  @override
  void setInputRegion(WlSurface resource, WlRegion? region) {
    // The region is copied: the program may change or destroy it after.
    surface
      .._inputSet = true
      .._pendingInput = switch (region?.handler) {
        final _RegionHandler handler => _Region(handler.region._parts),
        _ => null,
      };
  }

  @override
  void commit(WlSurface resource) => surface._commit();
}

/// The surface behind a `wl_surface` resource.
LinuxSurface _surfaceOf(WlSurface resource) =>
    (resource.handler! as _SurfaceHandler).surface;

/// A subsurface: a surface drawn on another, at a position, below or
/// above it and its other subsurfaces.
class _Subsurface {
  _Subsurface(this.surface, this.parent);
  final LinuxSurface surface;
  final LinuxSurface parent;

  /// In sync mode, the surface's commits wait for the parent's.
  bool sync = true;

  /// The position the parent's next commit applies.
  (int, int)? pendingPosition;

  void detach() {
    if (surface._sub != this) {
      return;
    }
    surface._sub = null;
    if (!parent._resource.destroyed) {
      parent._removeChild(surface);
    }
  }
}

class _SubcompositorHandler extends WlSubcompositorHandler {
  @override
  void getSubsurface(
    WlSubcompositor resource,
    WlSubsurface id,
    WlSurface surface,
    WlSurface parent,
  ) {
    final child = _surfaceOf(surface);
    final under = _surfaceOf(parent);
    if ((child._role != null && child._role != 'subsurface') ||
        child._sub != null) {
      resource.postError(
        WlSubcompositorError.badSurface,
        'the surface already has a role',
      );
      return;
    }
    for (LinuxSurface? s = under; s != null; s = s.parent) {
      if (s == child) {
        resource.postError(
          WlSubcompositorError.badParent,
          'a surface cannot sit on itself',
        );
        return;
      }
    }
    final sub = _Subsurface(child, under);
    child
      .._role = 'subsurface'
      .._sub = sub;
    under._addChild(child);
    id
      ..handler = _SubsurfaceHandler(sub)
      ..onDestroy(sub.detach);
  }
}

class _SubsurfaceHandler extends WlSubsurfaceHandler {
  _SubsurfaceHandler(this.sub);
  final _Subsurface sub;

  @override
  void setPosition(WlSubsurface resource, int x, int y) =>
      sub.pendingPosition = (x, y);

  @override
  void placeAbove(WlSubsurface resource, WlSurface sibling) =>
      _place(resource, sibling, above: true);

  @override
  void placeBelow(WlSubsurface resource, WlSurface sibling) =>
      _place(resource, sibling, above: false);

  void _place(WlSubsurface resource, WlSurface sibling, {required bool above}) {
    final other = _surfaceOf(sibling);
    if (sub.surface._sub != sub ||
        other == sub.surface ||
        (other != sub.parent && other.parent != sub.parent)) {
      resource.postError(
        WlSubsurfaceError.badSurface,
        'not the parent or a sibling',
      );
      return;
    }
    final stack = sub.parent._nextStack..remove(sub.surface);
    final at = stack.indexOf(other);
    stack.insert(above ? at + 1 : at, sub.surface);
  }

  @override
  void setSync(WlSubsurface resource) => sub.sync = true;

  @override
  void setDesync(WlSubsurface resource) {
    sub.sync = false;
    // What waited for the parent shows now.
    final surface = sub.surface;
    if (surface._cached case final cached? when !surface._synced) {
      surface._cached = null;
      surface._apply(cached);
    }
  }
}
