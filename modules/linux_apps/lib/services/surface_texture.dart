part of 'compositor.dart';

/// A pool's memory, held for as long as the pool is there or a picture in it
/// may have to be shown again.
class _PoolPixels {
  _PoolPixels._(this.shared);

  static final _held = Expando<_PoolPixels>();

  /// [pool]'s memory, or null when [textures] can't read it.
  static _PoolPixels? of(ShmPool pool, PictureTextures textures) {
    if (_held[pool] case final held?) return held;
    final number = pool.fd.number;
    final shared = number == null ? null : textures.open(number);
    if (shared == null) return null;
    final held = _PoolPixels._(shared);
    pool.onClose(held.drop);
    return _held[pool] = held;
  }

  final SharedPixels shared;
  int _users = 1;

  void hold() => _users++;

  void drop() {
    if (--_users == 0) shared.close();
  }
}

/// A picture on its way to a surface's texture. The program gets its buffer
/// back once it's there.
class _Drawing {
  _Drawing(this.shm, this._memory, {this.rows, this._buffer}) {
    _memory.hold();
  }

  final ShmBuffer shm;
  final _PoolPixels _memory;

  /// The rows that changed, from the first to after the last; null for all.
  (int, int)? rows;

  /// What the program waits for, or null when it has it back already.
  WlBuffer? _buffer;

  /// Runs once the program has its buffer back.
  void Function()? onDone;

  bool _dropped = false;

  SharedPixels get pixels => _memory.shared;

  /// Takes the place of [earlier], which never showed: what changed in it
  /// changes with this one.
  void replace(_Drawing earlier) {
    rows = switch ((rows, earlier.rows)) {
      ((final top, final bottom), (final top2, final bottom2)) => (
        math.min(top, top2),
        math.max(bottom, bottom2),
      ),
      _ => null,
    };
    // The same buffer again goes back only once.
    if (earlier._buffer == _buffer) earlier._buffer = null;
    earlier.drop();
  }

  /// Gives the buffer back.
  void finish() {
    final buffer = _buffer, done = onDone;
    _buffer = null;
    onDone = null;
    if (buffer != null && !buffer.destroyed) buffer.sendRelease();
    done?.call();
  }

  /// Gives the buffer back, and lets go of its memory.
  void drop() {
    finish();
    if (_dropped) return;
    _dropped = true;
    _memory.drop();
  }
}

/// Shows a surface's pictures in a texture, straight from the program's
/// memory: the newest one, when more came while one was drawn.
class _SurfaceTexture {
  _SurfaceTexture(
    this._textures, {
    required this.onTexture,
    required this.onFailed,
    required this.onDrawn,
  });

  final PictureTextures _textures;

  /// Told when [texture] is another one.
  final void Function() onTexture;

  /// Told when a picture can't be shown this way, and so none can.
  final void Function(ShmBuffer shm) onFailed;

  /// Told what a picture cost, in microseconds and bytes read.
  final void Function(int micros, int bytes) onDrawn;

  PictureTexture? get texture => _texture;
  PictureTexture? _texture;

  /// The picture shown or being drawn, and the one after it.
  _Drawing? _last, _next;
  bool _busy = false, _failed = false;

  /// Whether the surface is gone, and how many widgets show it still.
  bool _gone = false;
  int _viewers = 0;

  void draw(_Drawing drawing) {
    if (_next case final earlier?) drawing.replace(earlier);
    _next = drawing;
    if (!_busy) unawaited(_drawAll());
  }

  Future<void> _drawAll() async {
    _busy = true;
    while (true) {
      final drawing = _next;
      if (drawing == null) break;
      _next = null;
      _last?.drop();
      _last = drawing;
      if (!_failed && !await _draw(drawing)) _failed = true;
      if (_failed && _last == drawing && _next == null) {
        _set(null);
        onFailed(drawing.shm);
      }
      drawing.finish();
    }
    _busy = false;
  }

  /// False when [drawing] can't be shown.
  Future<bool> _draw(_Drawing drawing) async {
    final shm = drawing.shm;
    final solid = shm.format == WlShmFormat.xrgb8888;
    final last = _texture;
    final fits =
        last != null &&
        last.width == shm.width &&
        last.height == shm.height &&
        last.solid == solid;
    final texture = fits
        ? last
        : await _textures.create(shm.width, shm.height, solid: solid);
    var shown = texture != null;
    // The program may take the picture away meanwhile.
    if (texture != null && _last == drawing) {
      final rows = fits ? drawing.rows : null;
      final top = rows?.$1.clamp(0, shm.height) ?? 0;
      final bottom = rows?.$2.clamp(top, shm.height) ?? shm.height;
      if (bottom > top) {
        final watch = Stopwatch()..start();
        shown = await texture.show(
          drawing.pixels,
          offset: shm.offset,
          stride: shm.stride,
          top: top,
          bottom: bottom,
        );
        onDrawn(watch.elapsedMicroseconds, (bottom - top) * shm.width * 4);
      }
    }
    final wanted = _last == drawing;
    if (fits) return shown || !wanted;
    if (!shown || !wanted) {
      texture?.dispose();
      return !wanted;
    }
    texture!.onEmptied = _again;
    _set(texture);
    onTexture();
    return true;
  }

  /// Android took the picture away, and the program won't send it again by
  /// itself. Its memory still has it, or what the program draws next.
  void _again() {
    if (_next case final next?) {
      next.rows = null;
    } else if (_last case final last?) {
      draw(_Drawing(last.shm, last._memory));
    }
  }

  /// Shows nothing from now on, until the next picture.
  void clear() {
    _next?.drop();
    _last?.drop();
    _next = _last = null;
    _set(null);
  }

  void _set(PictureTexture? texture) {
    final last = _texture;
    _texture = texture;
    if (last == null) return;
    last.onEmptied = null;
    // It shows until the next frame has the new one.
    SchedulerBinding.instance.addPostFrameCallback((_) => last.dispose());
  }

  void show() => _viewers++;

  void unshow() {
    _viewers--;
    if (_gone && _viewers == 0) _set(null);
  }

  /// The program destroyed the surface. Its last picture stays for an Otter
  /// window that is closing.
  void dispose() {
    _gone = true;
    _next?.drop();
    _last?.drop();
    _next = _last = null;
    if (_viewers == 0) _set(null);
  }
}
