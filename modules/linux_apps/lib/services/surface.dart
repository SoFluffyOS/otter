part of 'compositor.dart';

/// A surface: the picture a program last committed to it, and the
/// subsurfaces it placed below or above it.
class LinuxSurface extends ChangeNotifier {
  LinuxSurface._(this._compositor, this._resource);

  final LinuxCompositor _compositor;
  final WlSurface _resource;

  /// Whether the program draws its window's title bar, if it said so in
  /// KDE's way, as GTK does.
  bool? _drawsTitleBar;

  /// The last picture committed, or null before the first or after the
  /// program took it away.
  LinuxFrame? frame;

  /// How many pictures have been committed.
  int frames = 0;

  /// What shows the picture on Android, which draws it by itself. Null
  /// before the first, and where [frame] has its pixels instead.
  PictureTexture? get texture => _onTexture?.texture;
  _SurfaceTexture? _onTexture;

  /// Whether pictures go through Dart although there are textures, because
  /// one couldn't be shown.
  bool _noTexture = false;

  /// A widget shows the surface from now on, until it calls [unshow].
  void show() {
    _viewers++;
    _onTexture?.show();
  }

  void unshow() {
    _viewers--;
    _onTexture?.unshow();
  }

  int _viewers = 0;

  /// How many of the picture's pixels make one point, as the program
  /// drew it for the screen's scale.
  int scale = 1;

  /// The part of the picture shown, in points of the picture at [scale];
  /// null for all of it.
  ({double x, double y, double width, double height})? source;

  /// The size the shown part is stretched to, in points; null for its own.
  ({int width, int height})? destination;

  /// Whether an X program draws it, whose pixels are the X screen's.
  bool _onX = false;

  /// The surface's size in points, or null while it has no picture.
  ({double width, double height})? get size {
    final drawn = _drawnSize;
    if (drawn == null || !_onX) return drawn;
    final scale = _compositor.xScale;
    return (width: drawn.width / scale, height: drawn.height / scale);
  }

  ({double width, double height})? get _drawnSize {
    if (frame == null) return null;
    if (destination case final d?) {
      return (width: d.width.toDouble(), height: d.height.toDouble());
    }
    if (source case final s?) return (width: s.width, height: s.height);
    final picture = frame!;
    return (width: picture.width / scale, height: picture.height / scale);
  }

  /// The part of the picture shown, in its own pixels.
  ({double x, double y, double width, double height})? get crop {
    final picture = frame;
    if (picture == null) return null;
    if (source case final s?) {
      return (
        x: s.x * scale,
        y: s.y * scale,
        width: s.width * scale,
        height: s.height * scale,
      );
    }
    return (
      x: 0,
      y: 0,
      width: picture.width.toDouble(),
      height: picture.height.toDouble(),
    );
  }

  /// Whether the program has been told its surface is on the screen.
  bool _entered = false;

  /// Whether a viewport or a fractional scale object already extends it.
  bool _hasViewport = false, _hasFraction = false;

  /// Where a subsurface sits on its parent, in the parent's pixels.
  int x = 0, y = 0;

  /// The surface this one sits on, for a subsurface.
  LinuxSurface? get parent => _sub?.parent;

  /// The surface at the bottom of this one's subsurface chain.
  LinuxSurface get _outermost {
    var surface = this;
    for (var up = parent; up != null; up = up.parent) {
      surface = up;
    }
    return surface;
  }

  /// The window it's part of, if any.
  LinuxWindow? get _shownIn {
    final top = _outermost;
    return top._window ?? top._popup?.window;
  }

  /// This surface among its subsurfaces, bottom first.
  late List<LinuxSurface> _stack = [this];

  /// The subsurfaces drawn under this one, bottom first.
  List<LinuxSurface> get below => _stack.sublist(0, _stack.indexOf(this));

  /// The subsurfaces drawn over this one, bottom first.
  List<LinuxSurface> get above => _stack.sublist(_stack.indexOf(this) + 1);

  /// The part of its picture a toplevel or popup calls its window,
  /// leaving out shadows drawn around it; null for the whole picture.
  Box? geometry;

  /// Whether [geometry] came with this commit.
  bool _geometryIsNew = false;

  /// Whether [geometry] covered the whole picture, without a shadow.
  bool _geometryIsWhole = false;

  /// Keeps a [geometry] that covered the whole picture doing so when the
  /// picture changes alone. Qt 5 says nothing of its new size when it has
  /// waited a tenth of a second for a frame, as while a keyboard opens.
  void _keepWhole() {
    final box = geometry, picture = size;
    if (box == null || picture == null) return;
    final whole =
        box.x == 0 &&
        box.y == 0 &&
        (picture.width - box.width).abs() < 1 &&
        (picture.height - box.height).abs() < 1;
    if (whole || _geometryIsNew) {
      _geometryIsWhole = whole;
    } else if (_geometryIsWhole) {
      geometry = (
        x: 0,
        y: 0,
        width: picture.width.round(),
        height: picture.height.round(),
      );
    }
    _geometryIsNew = false;
  }

  /// The role the program gave it: a toplevel's or a subsurface's.
  String? _role;
  LinuxPopup? _popup;
  _Subsurface? _sub;
  LinuxWindow? _window;

  /// Runs on each commit, before anything is applied, for the role.
  void Function()? _onCommit;

  /// How far the program asked to move the picture's top-left at the next
  /// commit, with `attach` or `offset`; only a cursor's role uses it.
  (int, int) _shift = (0, 0);

  /// Runs on a commit that moves the picture, for the role.
  void Function(int dx, int dy)? _onShift;

  /// The window geometry set since the last commit, applied by it.
  ({int x, int y, int width, int height})? _pendingGeometry;

  // What the next commit applies.
  WlBuffer? _buffer;
  bool _attached = false;

  /// The rows of the buffer the program says changed, top and bottom, in
  /// its pixels: null when it said none, or said so in surface points,
  /// which scale and cropping make costly to undo, so all of it is read.
  (int, int)? _damage;
  bool _damagedPoints = false;

  /// The last picture copied, which a picture with a few changed rows
  /// starts from.
  LinuxFrame? _copied;
  final _callbacks = <WlCallback>[];
  bool _inputSet = false;
  _Region? _pendingInput;
  List<LinuxSurface>? _pendingStack;
  int? _pendingScale;
  bool _sourceSet = false, _destinationSet = false;
  ({double x, double y, double width, double height})? _pendingSource;
  ({int width, int height})? _pendingDestination;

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
    if (_shift case (final dx, final dy) when dx != 0 || dy != 0) {
      _shift = (0, 0);
      _onShift?.call(dx, dy);
    }
    if (_pendingGeometry case final geometry?) {
      _pendingGeometry = null;
      this.geometry = geometry;
      _geometryIsNew = true;
    }
    var state = _State();
    if (_attached) {
      state.attached = true;
      final buffer = _buffer;
      if (buffer != null && !buffer.destroyed) {
        final shm = Shm.of(buffer);
        final rows = _damagedPoints ? null : _damage;
        final drawing = shm == null ? null : _drawing(shm, buffer, rows);
        if (drawing != null) {
          state
            ..drawing = drawing
            ..frame = (
              width: shm!.width,
              height: shm.height,
              format: shm.format,
              pixels: null,
            );
          _copied = null;
        } else {
          // The picture is copied now, so the buffer goes straight back.
          if (shm != null) state.frame = _copied = _copy(shm, rows);
          buffer.sendRelease();
        }
      }
    }
    _buffer = null;
    _attached = false;
    _damage = null;
    _damagedPoints = false;
    if (_inputSet) {
      state
        ..inputSet = true
        ..input = _pendingInput;
      _inputSet = false;
    }
    state.callbacks.addAll(_callbacks);
    _callbacks.clear();
    state.scale = _pendingScale;
    _pendingScale = null;
    if (_sourceSet) {
      state
        ..sourceSet = true
        ..source = _pendingSource;
      _sourceSet = false;
    }
    if (_destinationSet) {
      state
        ..destinationSet = true
        ..destination = _pendingDestination;
      _destinationSet = false;
    }
    if (_synced) {
      _cached = (_cached ?? _State())..merge(state);
      return;
    }
    if (_cached case final cached?) {
      _cached = null;
      state = cached..merge(state);
    }
    _apply(state);
    if (state.frame != null) _window?._drew();
  }

  /// The picture in [buffer] for a texture, or null when it goes through
  /// Dart: where there are no textures, and for a pointer's shape, which is
  /// too small and changes too often for one.
  _Drawing? _drawing(ShmBuffer shm, WlBuffer buffer, (int, int)? rows) {
    final textures = _compositor.textures;
    if (textures == null || _noTexture) return null;
    if (_role == null || _role == 'cursor') return null;
    final memory = _PoolPixels.of(shm.pool, textures);
    return memory == null
        ? null
        : _Drawing(shm, memory, rows: rows, buffer: buffer);
  }

  /// Shows [drawing] in the surface's texture.
  void _draw(_Drawing drawing) {
    var texture = _onTexture;
    if (texture == null) {
      texture = _onTexture = _SurfaceTexture(
        _compositor.textures!,
        onTexture: notifyListeners,
        onFailed: _drawFailed,
        onDrawn: _compositor._countPicture,
      );
      for (var i = 0; i < _viewers; i++) {
        texture.show();
      }
    }
    texture.draw(drawing);
  }

  /// From now on pictures go through Dart, the one in [shm] included.
  void _drawFailed(ShmBuffer shm) {
    _noTexture = true;
    if (shm.pool.fd.closed) return;
    frame = _copied = _copy(shm, null);
    frames += 1;
    notifyListeners();
  }

  /// Copies [shm]'s picture: only the [damage]d rows, over the last picture,
  /// when the program said which and the size is the same.
  LinuxFrame _copy(ShmBuffer shm, (int, int)? damage) {
    final watch = _compositor.log == null ? null : (Stopwatch()..start());
    final last = _copied;
    final row = shm.width * 4;
    final top = damage?.$1.clamp(0, shm.height) ?? 0;
    final bottom = damage?.$2.clamp(top, shm.height) ?? shm.height;
    var read = bottom - top;
    Uint8List pixels;
    final before = last?.pixels;
    // Past half the rows, as when scrolling, a whole read is cheaper than
    // starting from the last picture.
    if (damage != null &&
        read * 2 <= shm.height &&
        before != null &&
        last!.width == shm.width &&
        last.height == shm.height &&
        last.format == shm.format) {
      // setRange between typed lists is a memory move.
      pixels = Uint8List(before.length)..setRange(0, before.length, before);
      if (read > 0) {
        pixels.setRange(
          top * row,
          bottom * row,
          shm.read(top: top, rows: read),
        );
      }
    } else {
      pixels = shm.read();
      read = shm.height;
    }
    if (watch != null) {
      _compositor._countPicture(watch.elapsedMicroseconds, read * row);
    }
    return (
      width: shm.width,
      height: shm.height,
      format: shm.format,
      pixels: pixels,
    );
  }

  void _apply(_State state) {
    if (state.attached) {
      frame = state.frame;
      if (state.drawing case final drawing?) {
        _draw(drawing);
      } else {
        _onTexture?.clear();
      }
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
    if (state.scale case final scale?) {
      this.scale = scale;
    }
    if (state.sourceSet) {
      source = state.source;
    }
    if (state.destinationSet) {
      destination = state.destination;
    }
    if (!_entered && frame != null) {
      // Toolkits draw for the scale of the screens their surface is on.
      _entered = true;
      for (final output in _compositor._outputsOf(_resource.client)) {
        _resource.sendEnter(output);
      }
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
    _keepWhole();
    notifyListeners();
    _window?._changed();
    _popup?.window._changed();
    final callbacks = state.callbacks;
    if (callbacks.isEmpty) {
      return;
    }
    void next() => _nextFrame(() {
      final time = DateTime.now().millisecondsSinceEpoch & 0xffffffff;
      for (final callback in callbacks) {
        if (!callback.destroyed) {
          callback
            ..sendDone(time)
            ..destroy();
        }
      }
    });
    if (state.drawing case final drawing?) {
      // The program draws on once it has its buffer back, or it would take
      // another one.
      drawing.onDone = next;
    } else {
      next();
    }
  }

  /// Runs [callback] with the next frame that shows the surface's window.
  void _nextFrame(void Function() callback) {
    final window = _shownIn;
    if (window == null || window.closed) {
      _compositor.nextFrame(callback);
    } else {
      window._nextFrame(callback);
    }
  }

  /// The surface at ([x], [y]) in this one's points, topmost first, and
  /// the point in that surface as its program counts.
  (LinuxSurface, double, double)? _at(double x, double y) {
    for (final surface in _stack.reversed) {
      if (surface != this) {
        if (surface._at(x - surface.x, y - surface.y) case final hit?) {
          return hit;
        }
        continue;
      }
      final area = _drawnSize;
      final scale = _onX ? _compositor.xScale : 1.0;
      final (sx, sy) = (x * scale, y * scale);
      if (area != null &&
          sx >= 0 &&
          sy >= 0 &&
          sx < area.width &&
          sy < area.height &&
          (_input?.contains(sx, sy) ?? true)) {
        return (this, sx, sy);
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
    _cached?.drawing?.drop();
    _cached = null;
    _onTexture?.dispose();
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

  /// The picture itself, where [frame] doesn't have its pixels.
  _Drawing? drawing;
  bool inputSet = false;
  _Region? input;
  int? scale;
  bool sourceSet = false, destinationSet = false;
  ({double x, double y, double width, double height})? source;
  ({int width, int height})? destination;
  final callbacks = <WlCallback>[];

  /// Adds a later commit's state on top of this one.
  void merge(_State later) {
    if (later.attached) {
      if (drawing case final earlier?) {
        if (later.drawing case final next?) {
          next.replace(earlier);
        } else {
          earlier.drop();
        }
      } else if (attached) {
        // What changed in the one before isn't known.
        later.drawing?.rows = null;
      }
      attached = true;
      frame = later.frame;
      drawing = later.drawing;
    }
    if (later.inputSet) {
      inputSet = true;
      input = later.input;
    }
    callbacks.addAll(later.callbacks);
    scale = later.scale ?? scale;
    if (later.sourceSet) {
      sourceSet = true;
      source = later.source;
    }
    if (later.destinationSet) {
      destinationSet = true;
      destination = later.destination;
    }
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
    if (x != 0 || y != 0) offset(resource, x, y);
  }

  @override
  void offset(WlSurface resource, int x, int y) {
    final (dx, dy) = surface._shift;
    surface._shift = (dx + x, dy + y);
  }

  @override
  void damage(WlSurface resource, int x, int y, int width, int height) =>
      surface._damagedPoints = true;

  @override
  void damageBuffer(WlSurface resource, int x, int y, int width, int height) {
    if (width <= 0 || height <= 0) return;
    final (top, bottom) = surface._damage ?? (y, y + height);
    surface._damage = (
      y < top ? y : top,
      y + height > bottom ? y + height : bottom,
    );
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
  void setBufferScale(WlSurface resource, int scale) {
    if (scale < 1) {
      resource.postError(WlSurfaceError.invalidScale, 'a scale of $scale');
      return;
    }
    surface._pendingScale = scale;
  }

  @override
  void commit(WlSurface resource) => surface._commit();
}

class _ViewporterHandler extends WpViewporterHandler {
  @override
  void getViewport(WpViewporter resource, WpViewport id, WlSurface surface) {
    final state = _surfaceOf(surface);
    if (state._hasViewport) {
      resource.postError(
        WpViewporterError.viewportExists,
        'the surface has a viewport',
      );
      return;
    }
    state._hasViewport = true;
    id
      ..handler = _ViewportHandler(state)
      ..onDestroy(() {
        // Without its viewport, the surface takes its picture's size again.
        state
          .._hasViewport = false
          .._sourceSet = true
          .._pendingSource = null
          .._destinationSet = true
          .._pendingDestination = null;
      });
  }
}

class _ViewportHandler extends WpViewportHandler {
  _ViewportHandler(this.surface);
  final LinuxSurface surface;

  @override
  void setSource(
    WpViewport resource,
    double x,
    double y,
    double width,
    double height,
  ) {
    if (x == -1 && y == -1 && width == -1 && height == -1) {
      surface
        .._sourceSet = true
        .._pendingSource = null;
      return;
    }
    if (x < 0 || y < 0 || width <= 0 || height <= 0) {
      resource.postError(WpViewportError.badValue, 'a bad source rectangle');
      return;
    }
    surface
      .._sourceSet = true
      .._pendingSource = (x: x, y: y, width: width, height: height);
  }

  @override
  void setDestination(WpViewport resource, int width, int height) {
    if (width == -1 && height == -1) {
      surface
        .._destinationSet = true
        .._pendingDestination = null;
      return;
    }
    if (width <= 0 || height <= 0) {
      resource.postError(WpViewportError.badValue, 'a bad destination size');
      return;
    }
    surface
      .._destinationSet = true
      .._pendingDestination = (width: width, height: height);
  }
}

class _FractionalScaleManagerHandler extends WpFractionalScaleManagerV1Handler {
  _FractionalScaleManagerHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void getFractionalScale(
    WpFractionalScaleManagerV1 resource,
    WpFractionalScaleV1 id,
    WlSurface surface,
  ) {
    final state = _surfaceOf(surface);
    if (state._hasFraction) {
      resource.postError(
        WpFractionalScaleManagerV1Error.fractionalScaleExists,
        'the surface has a fractional scale',
      );
      return;
    }
    state._hasFraction = true;
    compositor._fractions.add(id);
    id
      ..handler = _FractionalScaleHandler()
      ..onDestroy(() {
        state._hasFraction = false;
        compositor._fractions.remove(id);
      })
      ..sendPreferredScale(compositor._preferredScale);
  }
}

class _FractionalScaleHandler extends WpFractionalScaleV1Handler {}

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
