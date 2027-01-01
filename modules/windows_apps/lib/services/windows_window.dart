import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:otter_windows_apps/services/host_messages.dart';
import 'package:otter_windows_apps/services/windows_link.dart';
import 'package:wayland_server/wayland_server.dart' show Fd;

/// What a window shows: [height] rows of [width] pixels, four bytes each
/// in the order blue, green, red, alpha, with no gaps.
typedef WindowsPicture = ({int width, int height, Uint8List pixels});

/// One window of a Windows program, and Otter's view of it.
class WindowsWindow extends ChangeNotifier {
  WindowsWindow(
    this.id, {
    required this._program,
    required this._title,
    required this._minimized,
    required this._connect,
    required this._session,
    this._textures,
  });

  /// Windows' number for it.
  final int id;
  final LinkConnect _connect;

  /// Sends a line for the whole of Windows.
  final void Function(String line) _session;

  /// Makes the textures it shows in, or null to have pictures go through
  /// Dart as [picture].
  PictureTextures? _textures;

  String _program, _title;
  bool _minimized;
  WindowsIcon? _icon;
  bool _closed = false;

  /// The path of the program it belongs to, as Windows writes it.
  String get program => _program;

  /// The program's file name, in lower case: Windows makes no difference.
  String get file => windowsFileName(_program);
  String get title => _title;
  bool get minimized => _minimized;
  WindowsIcon? get icon => _icon;

  /// Whether Windows closed it.
  bool get closed => _closed;

  WindowsLink? _link;
  Fd? _memory;
  HostFrame? _frame;

  /// What it shows on Android, which draws there by itself. Null before the
  /// first picture, and where [picture] has it instead.
  PictureTexture? get texture => _texture;
  PictureTexture? _texture;

  /// The memory of [_frame], for [_texture].
  SharedPixels? _pixels;

  /// The last picture on its way to [_texture].
  Future<void> _drawing = Future.value();

  /// How many widgets show it.
  int _viewers = 0;

  /// What it shows, or null before the first picture. The pixels change in
  /// place: [pictures] tells one picture from the next.
  WindowsPicture? get picture => _picture;
  WindowsPicture? _picture;

  /// How many times the picture changed.
  int get pictures => _pictures;
  int _pictures = 0;

  /// Where text goes in the picture, or null for nowhere.
  Rect? get caret => _caret;
  Rect? _caret;

  /// What a finger does at the place it last touched.
  HostTouch? get touch => _touch;
  HostTouch? _touch;

  /// The pointer's shape, one of Windows' `IDC_` numbers, or 0 for none.
  int get pointer => _pointer;
  int _pointer = arrow;

  /// Windows' `IDC_ARROW`.
  static const arrow = 32512;

  /// Who draws its title bar.
  WindowsTitleBar get titleBar => _titleBar;
  WindowsTitleBar _titleBar = WindowsTitleBar.none;

  /// The size it's meant to have in the screen's pixels when it can't have
  /// another, or null. Where the screen is too narrow for that, it's no
  /// higher than what shows.
  (int, int)? get fixedSize {
    final fixed = _fixedSize;
    if (fixed == null) return null;
    final (width, height) = fixed;
    final across = _width > 0
        ? (_width / width).clamp(_smallest, _wanted).toDouble()
        : _wanted;
    return ((width * _wanted).round(), (height * across).round());
  }

  (int, int)? _fixedSize;

  /// The size of a window without any frame, such as a game's. It keeps that
  /// size, and the picture grows and shrinks with the Otter window.
  (int, int)? _bareSize;

  /// The smallest size its program takes when it can have several.
  (int, int) _leastSize = (0, 0);

  /// How much larger it's meant to be shown: more than 1 for a program made
  /// for screens with larger pixels, which would be tiny.
  double _wanted = 1;

  /// How many of the screen's pixels, across and down, one of the picture's
  /// takes: as many as it's meant to have, or fewer where the Otter window
  /// has no room for that, so that no button is out of reach.
  /// A window without a frame fills the Otter window.
  double get scale {
    if (_width <= 0 || _height <= 0) return 1;
    final fixed = _bareSize ?? _fixedSize;
    if (fixed == null) {
      final (width, height) = _leastSize;
      final room = math.min(
        _width / math.max(width, 1),
        _height / math.max(height, 1),
      );
      return room.clamp(_smallest, 1).toDouble();
    }
    final room = math.min(_width / fixed.$1, _height / fixed.$2);
    final most = _bareSize == null ? _wanted : double.infinity;
    return room.clamp(_smallest, most).toDouble();
  }

  /// Where the picture starts, in the screen's pixels from the top left of
  /// the Otter window's inside.
  Offset get origin {
    final bare = _bareSize;
    if (bare == null) return Offset.zero;
    return Offset(
      math.max(0, (_width - bare.$1 * scale) / 2),
      math.max(0, (_height - bare.$2 * scale) / 2),
    );
  }

  /// Where in the picture [at] is, a place in the Otter window's inside in
  /// the screen's pixels.
  Offset toPicture(Offset at) => (at - origin) / scale;

  /// Below this nobody could read it.
  static const _smallest = .4;

  /// Told when the program's own title bar is used.
  void Function(WindowsWish wish)? onWish;

  /// The height it has room for, in the screen's pixels. It's more than its
  /// Otter window shows while the on-screen keyboard takes some.
  int get height => _height;

  int _width = 0, _height = 0;
  bool _visible = true;

  /// Windows doesn't make a view smaller than this many pixels.
  static const _least = 200;

  /// The size of the Otter window's inside, in the screen's pixels: the
  /// program's window takes the same, or less if it's enlarged.
  void resize(int width, int height) {
    if (width == _width && height == _height) return;
    _width = width;
    _height = height;
    _show();
  }

  /// Whether anybody sees it. Windows doesn't draw it while nobody does.
  set visible(bool value) {
    if (value == _visible) return;
    _visible = value;
    _show();
  }

  void _show() {
    if (_closed || _width <= 0 || _height <= 0) return;
    final scale = this.scale;
    int at(int size) => _visible ? math.max(_least, size) : 0;
    final (width, height) =
        _bareSize ?? ((_width / scale).round(), (_height / scale).round());
    final hello = 'v $id ${at(width)} ${at(height)}';
    if (_link case final link?) {
      link.send(hello);
      return;
    }
    if (!_visible) return;
    _link = WindowsLink(_connect, hello: hello, onMessage: _take)..send('g');
  }

  void _take(HostMessage message, Fd? memory) {
    switch (message) {
      case HostFrame():
        _memory?.close();
        _memory = memory;
        _frame = message;
        _pixels?.close();
        final number = memory?.number;
        _pixels = number == null ? null : _textures?.open(number);
        // The first damage covers all of it. The last picture shows till
        // then.
        return;
      case HostDamage():
        if (_pixels case final pixels?) {
          final frame = _frame!;
          _drawing = _drawing.then((_) => _draw(pixels, frame, message));
          return;
        }
        if (!_copy(message)) return;
      case HostCaret(:final caret):
        if (caret == _caret) return;
        _caret = caret;
      case HostTouch():
        _touch = message;
      case HostPointer(:final shape):
        _pointer = shape;
      case HostMouseHeld(:final held):
        _held = held;
        _rest = Offset.zero;
      case HostTitleBar(:final bar, :final width, :final height):
        final before = (scale, _bareSize);
        _titleBar = bar;
        final size = width > 0 && height > 0 ? (width, height) : null;
        _bareSize = bar == WindowsTitleBar.none ? size : null;
        _fixedSize = bar == WindowsTitleBar.none ? null : size;
        _leastSize = (message.leastWidth, message.leastHeight);
        _wanted = message.scale;
        if ((scale, _bareSize) != before) _show();
      case HostWish(:final wish):
        onWish?.call(wish);
        return;
      case HostMinimized():
        _minimized = true;
      case HostGone():
        markClosed();
        return;
      default:
        memory?.close();
        return;
    }
    notifyListeners();
  }

  /// Shows what changed in the picture in [pixels], or all of it without
  /// [damage], and lets Windows go on drawing.
  Future<void> _draw(
    SharedPixels pixels,
    HostFrame frame,
    HostDamage? damage,
  ) async {
    // Another memory took its place, or the window closed.
    if (pixels != _pixels) {
      if (damage != null) _link?.send('g');
      return;
    }
    final last = _texture;
    final fits =
        last != null &&
        last.width == frame.width &&
        last.height == frame.height;
    final texture = fits
        ? last
        : await _textures?.create(frame.width, frame.height);
    final top = fits && damage != null ? damage.y.clamp(0, frame.height) : 0;
    final bottom = fits && damage != null
        ? (damage.y + damage.height).clamp(top, frame.height)
        : frame.height;
    final shown =
        texture != null &&
        await texture.show(
          pixels,
          offset: frame.offset,
          stride: frame.stride,
          top: top,
          bottom: bottom,
        );
    if (_closed || pixels != _pixels) {
      if (!fits) texture?.dispose();
      if (damage != null) _link?.send('g');
      return;
    }
    if (!shown) {
      // From now on through Dart, this picture included.
      _textures = null;
      _pixels = null;
      pixels.close();
      if (!fits) texture?.dispose();
      _setTexture(null);
      if (_copy(HostDamage(0, 0, frame.width, frame.height))) {
        notifyListeners();
      }
      return;
    }
    _pictures++;
    if (damage != null) _link?.send('g');
    if (fits) return;
    texture.onEmptied = _drawAgain;
    _setTexture(texture);
    notifyListeners();
  }

  /// Android took the picture away: Windows won't send it again by itself.
  void _drawAgain() {
    final pixels = _pixels, frame = _frame;
    if (pixels == null || frame == null) return;
    _drawing = _drawing.then((_) => _draw(pixels, frame, null));
  }

  void _setTexture(PictureTexture? texture) {
    final last = _texture;
    _texture = texture;
    // It shows until the next frame has the new one.
    if (last != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => last.dispose());
    }
  }

  /// A widget shows it from now on, until it calls [unshow].
  void show() => _viewers++;

  void unshow() {
    _viewers--;
    _letGo();
  }

  /// Lets go of the texture of a closed window once nobody shows it.
  void _letGo() {
    if (_closed && _viewers == 0) _setTexture(null);
  }

  /// Takes the rows that changed from shared memory and lets Windows go on
  /// drawing.
  bool _copy(HostDamage damage) {
    final memory = _memory, frame = _frame;
    if (memory == null || frame == null) return false;
    final row = frame.width * 4;
    var picture = _picture;
    var top = damage.y.clamp(0, frame.height);
    var bottom = (damage.y + damage.height).clamp(top, frame.height);
    if (picture == null ||
        picture.width != frame.width ||
        picture.height != frame.height) {
      picture = (
        width: frame.width,
        height: frame.height,
        pixels: Uint8List(row * frame.height),
      );
      top = 0;
      bottom = frame.height;
    }
    final pixels = picture.pixels;
    try {
      final file = memory.file;
      if (frame.stride == row) {
        file.setPositionSync(frame.offset + top * row);
        file.readIntoSync(pixels, top * row, bottom * row);
      } else {
        for (var y = top; y < bottom; y++) {
          file.setPositionSync(frame.offset + y * frame.stride);
          file.readIntoSync(pixels, y * row, (y + 1) * row);
        }
      }
    } on FileSystemException {
      // Without an answer Windows draws nothing more, so it always gets one.
      _link?.send('g');
      return false;
    }
    _picture = picture;
    _pictures++;
    _link?.send('g');
    return true;
  }

  /// What the engine said about the window as a whole.
  void update(HostWindow window) {
    if (window.program == _program &&
        window.title == _title &&
        window.minimized == _minimized) {
      return;
    }
    _program = window.program;
    _title = window.title;
    _minimized = window.minimized;
    notifyListeners();
  }

  set icon(WindowsIcon? value) {
    _icon = value;
    notifyListeners();
  }

  /// Windows closed it, or ended. Lets go of everything it holds; its last
  /// picture stays for an Otter window that is closing.
  void markClosed() {
    if (_closed) return;
    _closed = true;
    _drop();
    notifyListeners();
  }

  void _drop() {
    _link?.close();
    _link = null;
    _pixels?.close();
    _pixels = null;
    _letGo();
    _memory?.close();
    _memory = null;
  }

  /// Asks its program to close it. The program may ask back, or refuse.
  void close() => _session('x $id');

  // Input, at pixels of the picture.

  /// Whether the person is here now. Being here brings back a minimized
  /// window too.
  set active(bool value) {
    _active = value;
    if (!value) return;
    _minimized = false;
    _link?.send('f');
  }

  bool _active = false;

  /// Takes the keyboard again if the person is here and something else in
  /// Windows took it. A dialog of this window keeps it.
  void keepFocus() {
    if (_active && !_minimized) _link?.send('f');
  }

  /// Whether the person is in a game that turns its view with the mouse. How
  /// far the mouse went matters then, and not where the pointer is.
  bool get holdsMouse => _held && _active && !_closed;
  bool _held = false;

  /// What is left of a movement too small to send.
  Offset _rest = Offset.zero;

  /// The pointer is at [x], [y] with [buttons] down: 1 the left one, 2 the
  /// right one, 4 the middle one, 8 and 16 the ones at a mouse's side. It went
  /// [moved] of the screen's pixels to get there, which a game takes as they
  /// are, however large it shows.
  void point(int x, int y, int buttons, {Offset moved = Offset.zero}) {
    if (_taken) {
      // Windows knows of no press meanwhile.
      if (buttons == 0) _taken = false;
      return;
    }
    _at = (x, y);
    if (!_held) {
      _link?.send('m $x $y $buttons');
      return;
    }
    _rest += moved;
    final dx = _rest.dx.truncate(), dy = _rest.dy.truncate();
    _rest -= Offset(dx.toDouble(), dy.toDouble());
    _link?.send('m $x $y $buttons $dx $dy');
  }

  (int, int) _at = (0, 0);
  bool _taken = false;

  /// The press that is down moves the Otter window from now on: for Windows
  /// it's over.
  void takePress() {
    if (_taken) return;
    _link?.send('m ${_at.$1} ${_at.$2} 0');
    _taken = true;
  }

  /// Turns the wheel, 120 for a notch, away from the person or [sideways]
  /// to the right.
  void wheel(int delta, {bool sideways = false}) =>
      _link?.send('${sideways ? 'h' : 'w'} $delta');

  /// Presses or lets go of the key with Windows' code [key], which types
  /// [character] on the person's keyboard.
  void key(int key, {required bool pressed, int character = 0}) => _link?.send(
    'k $key ${pressed ? 1 : 0}${character == 0 ? '' : ' $character'}',
  );

  /// Presses and lets go of [key] [times] times.
  void press(int key, [int times = 1]) {
    for (var i = 0; i < times; i++) {
      this.key(key, pressed: true);
      this.key(key, pressed: false);
    }
  }

  /// Types [text], with Enter for each line break.
  void type(String text) {
    final lines = text.replaceAll('\r', '').split('\n');
    for (final (i, line) in lines.indexed) {
      if (i > 0) press(0x0d);
      if (line.isNotEmpty) _link?.send('t $line');
    }
  }

  /// Puts [text] on Windows' clipboard, before what is sent next.
  void offer(String text) => _link?.send('p ${escapeText(text)}');
}

/// The last part of [path] as Windows writes it, in lower case.
String windowsFileName(String path) =>
    path.substring(path.lastIndexOf(r'\') + 1).toLowerCase();
