import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:otter_linux_apps/services/positioner.dart';
import 'package:otter_linux_apps/services/kde_decoration.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:otter_linux_apps/services/x11/connection.dart';
import 'package:otter_linux_apps/services/x11/requests.dart';
import 'package:wayland_server/wayland_server.dart';

part 'activation.dart';
part 'clipboard.dart';
part 'drag.dart';
part 'idle_inhibit.dart';
part 'pen.dart';
part 'pointer_hold.dart';
part 'popup.dart';
part 'seat.dart';
part 'surface.dart';
part 'surface_texture.dart';
part 'text_input.dart';
part 'x_clipboard.dart';
part 'x_drag.dart';
part 'xwm.dart';

/// The interfaces Linux programs are offered.
const Map<String, ResourceFactory> linuxInterfaces = {
  ...knownInterfaces,
  ...kdeDecorationInterfaces,
};

/// A Linux program's window, with the last picture it drew: an
/// `xdg_toplevel`, or an X program's window through Xwayland.
class LinuxWindow extends ChangeNotifier {
  LinuxWindow._(
    this._compositor,
    XdgToplevel toplevel,
    XdgSurface xdg,
    this.surface,
  ) : _toplevel = toplevel,
      _xdg = xdg,
      _x = null;

  LinuxWindow._x(this._compositor, _XWindow x, this.surface)
    : _toplevel = null,
      _xdg = null,
      _x = x;

  final LinuxCompositor _compositor;
  final XdgToplevel? _toplevel;
  final XdgSurface? _xdg;
  final _XWindow? _x;

  /// Whether an X program drew the window, through Xwayland.
  bool get isX => _x != null;

  /// The surface the window shows, with its subsurfaces.
  final LinuxSurface surface;

  /// The size last asked of the program, or null while it picks its own.
  ({int width, int height})? size;

  /// The part of its pictures the program calls the window, leaving out
  /// shadows it draws around it; null when that's the whole picture.
  Box? get geometry => surface.geometry;

  final _popups = <LinuxPopup>[];

  /// The menus and other popups open over the window, bottom first.
  List<LinuxPopup> get popups => List.unmodifiable(_popups);

  /// Closes the window's popups, as a click elsewhere does.
  void dismissPopups() {
    for (final popup in _popups.reversed.toList()) {
      popup._dismiss();
    }
  }

  /// The surface at ([x], [y]) in the window's surface, popups first, and
  /// the point in that surface's points.
  (LinuxSurface, double, double)? _hit(double x, double y) {
    for (final popup in _popups.reversed) {
      if (popup.surface._at(x - popup.x, y - popup.y) case final hit?) {
        return hit;
      }
    }
    return surface._at(x, y);
  }

  /// The largest size the program will draw the window, on each axis;
  /// 0 for no limit. A dialog that can't be resized sets it to its size.
  ({int width, int height}) maxSize = (width: 0, height: 0);

  /// The smallest size the program will draw the window; 0 for no limit.
  ({int width, int height}) minSize = (width: 0, height: 0);

  /// The window this one belongs to, as a program's dialog belongs to its
  /// main window; null for a window of its own.
  LinuxWindow? parent;

  /// Whether this window is a dialog that blocks its [parent] until it's
  /// answered, as the program said with `xdg_dialog_v1`.
  bool modal = false;

  /// Whether the program asked for the window to stay in front of others,
  /// which only X programs can.
  bool above = false;

  /// What browsers call the window of a video they popped out, in the
  /// languages Otter speaks. Wayland has nothing else to know it by.
  static const _poppedOut = {
    'picture in picture',
    'hình trong hình',
    'ảnh trong ảnh',
  };

  /// Whether it is a video popped out of a browser, to play along.
  bool get poppedOut =>
      _poppedOut.contains(title.toLowerCase().replaceAll('-', ' '));

  /// Whether the window belongs in front of others, as the program sees it.
  bool get staysOnTop => above || poppedOut;

  /// The program's `xdg_dialog_v1` for this window, if it made one.
  XdgDialogV1? _dialog;

  /// The window's size when the program draws it at one size only, as a
  /// dialog that can't be resized; null otherwise.
  ({int width, int height})? get fixedSize =>
      maxSize == minSize && maxSize.width > 0 && maxSize.height > 0
      ? maxSize
      : null;

  /// The field the program is editing, while it wants text from the
  /// on-screen keyboard; null otherwise.
  LinuxTextField? textField;

  /// Whether the program counts up [textTaps] for each tap in its field,
  /// so that a tap without one was on a button, a menu or the like.
  bool tellsTaps = false;

  /// How many taps the program said landed in its field.
  int textTaps = 0;

  /// How many times the program asked the keyboard to finish the word it's
  /// composing, as when a tap moved the cursor.
  int textResets = 0;

  /// The text around the cursor in the field being edited, as the program
  /// last told it; null when it doesn't say.
  CursorText? surroundingText;

  /// Sends what the on-screen keyboard did to the field being edited: the
  /// [before] and [after] text on either side of the cursor goes, [commit]
  /// is inserted, and [preedit] shows a word still being composed.
  void editText({
    String before = '',
    String after = '',
    String commit = '',
    String preedit = '',
  }) {
    if (closed) return;
    final input = _compositor._editing;
    if (input == null || input.client != client) {
      // A program without text input, such as one under Xwayland, gets
      // the keys that type the text.
      type(commit);
      return;
    }
    input.edit(before: before, after: after, commit: commit, preedit: preedit);
  }

  /// The window's title, as the program sets it.
  String title = '';

  /// The program's id, such as `org.gnome.TextEditor`, matching its
  /// `.desktop` file.
  String appId = '';

  /// The last picture the program committed, or null before the first.
  LinuxFrame? get frame => surface.frame;

  /// How many pictures it has committed.
  int get frames => surface.frames;

  /// The client the window belongs to: Xwayland's, for an X window.
  Client get client => surface._resource.client;

  /// Whether the program has closed the window.
  bool get closed => _toplevel?.destroyed ?? _gone;
  bool _gone = false;

  /// Asks the program to close the window, as its close button does. It
  /// may ask first about unsaved work, or refuse.
  void close() {
    if (closed) return;
    _toplevel?.sendClose();
    _x?.close();
  }

  /// The `wp_cursor_shape_device_v1` shape the program picked for the
  /// pointer over the window, [noCursor] or [pictureCursor].
  int get cursor => _cursor;
  int _cursor = WpCursorShapeDeviceV1Shape.defaultValue;
  set cursor(int value) {
    if (value == _cursor && _cursorPicture == null) return;
    _cursor = value;
    _cursorPicture = null;
    _changed();
  }

  /// The program hid the pointer.
  static const noCursor = 0;

  /// The program draws the pointer itself, in [cursorPicture].
  static const pictureCursor = -1;

  /// The picture the program draws for the pointer over the window, and
  /// the point in it at the pointer's tip, while [cursor] is
  /// [pictureCursor]; GTK 3 draws its pointers this way.
  ({LinuxSurface surface, int x, int y})? get cursorPicture => _cursorPicture;
  ({LinuxSurface surface, int x, int y})? _cursorPicture;

  void _showCursor(LinuxSurface surface, int x, int y) {
    _cursor = pictureCursor;
    _cursorPicture = (surface: surface, x: x, y: y);
    _changed();
  }

  /// Whether the program was asked to close a while ago and hasn't, which
  /// the window shows.
  bool get stuck => _stuck;
  bool _stuck = false;
  set stuck(bool value) {
    if (value == _stuck) return;
    _stuck = value;
    _changed();
  }

  /// Ends the program's connection, which makes it quit, for one that
  /// ignores [close]. Its other windows close too.
  void forceQuit() {
    _compositor.log?.call('force quit');
    // Xwayland's connection serves every X program: only this one ends.
    if (_x case final x?) {
      x.kill();
    } else {
      client.close();
    }
  }

  /// Moves an X window to ([x], [y]) on the X screen, in points, where its
  /// Otter window is, so menus the program places on the screen land next
  /// to it. Wayland programs don't know where their windows are.
  void moveTo(int x, int y) => _x?.moveTo(x, y);

  /// Gives the window [width] × [height] points. The program is asked for
  /// that size, or for one of the same shape when it can't be so small:
  /// shown smaller, it fills the window then.
  void resize(int width, int height) {
    _room = (width: width, height: height);
    _ask();
  }

  /// What Otter has for the window.
  ({int width, int height})? _room;

  void _ask() {
    final room = _room;
    if (closed || room == null) return;
    var asked = room;
    // X windows' programs are told where their windows are on the screen,
    // which has to be true.
    if (_toplevel != null && room.width > 0 && room.height > 0) {
      final grow = [
        1.0,
        minSize.width / room.width,
        minSize.height / room.height,
      ].reduce(math.max);
      int axis(int own, int max) {
        final grown = (own * grow).round();
        return max > 0 ? math.min(grown, max) : grown;
      }

      if (grow > 1) {
        asked = (
          width: axis(room.width, maxSize.width),
          height: axis(room.height, maxSize.height),
        );
      }
    }
    if (size == asked) return;
    size = asked;
    _configure();
  }

  /// How large the program draws its window now, in points, without its
  /// shadow; null before its first picture.
  ({double width, double height})? get drawnSize {
    final picture = surface.size, geometry = this.geometry;
    if (picture == null) return null;
    return (
      width: geometry?.width.toDouble() ?? picture.width,
      height: geometry?.height.toDouble() ?? picture.height,
    );
  }

  /// The size the program draws its window at when that isn't the one Otter
  /// has for it, as a game with a size of its own does; null for a program
  /// that follows. It's known once the program has answered the newest size
  /// with a picture, so it stays as it was while a window is being sized.
  ({double width, double height})? get keptSize => _keptSize;
  ({double width, double height})? _keptSize;

  /// Whether the program has drawn its window yet.
  bool _hasDrawn = false;

  /// The configure the program hasn't answered yet.
  int? _asking;

  /// Runs after each picture the program drew.
  void _drew() {
    final asked = _room, drawn = drawnSize;
    if (drawn != null && !_hasDrawn) {
      _hasDrawn = true;
      _changed();
    }
    if (_toplevel == null || _asking != null || drawn == null) return;
    final (:width, :height) = drawn;
    // A picture in the screen's pixels may be off by part of a point.
    final follows =
        asked == null ||
        (width - asked.width).abs() < 1 && (height - asked.height).abs() < 1;
    final kept = follows ? null : (width: width, height: height);
    if (kept == _keptSize) return;
    _keptSize = kept;
    _changed();
    if (kept != null) _offer(kept);
  }

  /// The size the program chose that Otter's window was last asked to have,
  /// and when.
  ({double width, double height})? _offered;
  final _sinceOffer = Stopwatch();

  /// The program made its window larger itself, as GIMP does for the first
  /// picture opened in it: Otter's grows with it, or else the program is
  /// asked for the size once more. One that won't have it is left alone.
  void _offer(({double width, double height}) kept) {
    final room = _room, own = size;
    if (room == null || own == null || closed) return;
    bool larger(({int width, int height}) than) =>
        kept.width - than.width >= 1 || kept.height - than.height >= 1;
    // What it was asked for may be larger: see [_ask].
    if (!larger(room) || !larger(own)) return;
    if (kept == _offered &&
        _sinceOffer.isRunning &&
        _sinceOffer.elapsed < const Duration(seconds: 2)) {
      return;
    }
    _offered = kept;
    _sinceOffer
      ..reset()
      ..start();
    onRequest?.call(LinuxWindowGrow(kept.width, kept.height));
  }

  /// Asks the program once more for the size the window has.
  void askAgain() {
    if (_configured && !closed) _configure();
  }

  /// Whether the program has had its first configure.
  bool _configured = false;

  /// The program's `zxdg_toplevel_decoration_v1`, if it asked for one.
  ZxdgToplevelDecorationV1? _decoration;

  /// Whether the program said with it that it would rather draw the frame,
  /// as Chromium does with its tabs.
  bool _wantsFrame = false;

  /// Whether the program draws the window's frame itself, as GTK does with
  /// its header bar: it didn't ask for Otter's before the window first
  /// showed, or asked to draw its own, and doesn't show a picture without
  /// one.
  bool get drawsFrame => _drawsFrame && !_bare;
  bool _drawsFrame = false;

  /// What the program said about it, with `xdg-decoration` or in KDE's way.
  bool get _saidItDraws =>
      _decoration == null ? surface._drawsTitleBar ?? true : _wantsFrame;

  /// Whether the program draws no frame at all, although it didn't ask for
  /// Otter's. One that draws its own has a shadow or a border around it, so
  /// it says where in its picture the window is (`set_window_geometry`).
  /// This one has shown a picture and never did.
  bool _bare = false;

  /// Whether the window's Otter window should leave out its title bar: the
  /// program draws its own frame, and can grow to fill the window. A
  /// dialog that can't, which GTK gives no title bar, keeps Otter's.
  bool get frameless => drawsFrame && maxSize.width == 0 && maxSize.height == 0;

  /// What the program asks of its window from a title bar of its own:
  /// to move it, size it, maximize, minimize or show its menu.
  void Function(LinuxWindowRequest request)? onRequest;

  /// Whether the window has the focus, which the program shows.
  bool get activated => _states.contains(XdgToplevelState.activated);
  set activated(bool value) => _setState(XdgToplevelState.activated, value);

  /// Tells the program how its window is placed: [maximized], or against
  /// the work area's edges, so it leaves out the shadows and rounded
  /// corners it draws there.
  void place({
    bool maximized = false,
    bool left = false,
    bool right = false,
    bool top = false,
    bool bottom = false,
  }) {
    final tiled = (_toplevel?.version ?? 0) >= 2;
    final next = {
      ..._states.where((s) => s == XdgToplevelState.activated),
      if (maximized) XdgToplevelState.maximized,
      if (tiled && left) XdgToplevelState.tiledLeft,
      if (tiled && right) XdgToplevelState.tiledRight,
      if (tiled && top) XdgToplevelState.tiledTop,
      if (tiled && bottom) XdgToplevelState.tiledBottom,
    };
    if (next.length == _states.length && next.containsAll(_states)) return;
    _states
      ..clear()
      ..addAll(next);
    if (_configured && !closed) _configure();
  }

  /// Whether the program was last told its window is maximized.
  bool get maximized => _states.contains(XdgToplevelState.maximized);

  final _states = <int>{};

  void _setState(int state, bool on) {
    if (_states.contains(state) == on) return;
    on ? _states.add(state) : _states.remove(state);
    if (_configured && !closed) _configure();
  }

  void _configure() {
    _configured = true;
    final asked = size;
    if (_x case final x?) {
      x.configure(asked, maximized: maximized, activated: activated);
      return;
    }
    final states = ByteData(_states.length * 4);
    for (final (i, state) in _states.indexed) {
      states.setUint32(i * 4, state, Endian.host);
    }
    _toplevel!.sendConfigure(
      asked?.width ?? 0,
      asked?.height ?? 0,
      states.buffer.asUint8List(),
    );
    final serial = _asking = _xdg!.client.server.nextSerial();
    _xdg.sendConfigure(serial);
  }

  /// What's being dragged out of a program's window, if anything.
  LinuxDrag? get drag => _compositor._seat._drag;

  /// Starts dragging files of the device over programs' windows, by the
  /// [paths] programs know them by; null while something else is dragged.
  LinuxDrag? dragFiles(List<String> paths) =>
      _compositor._seat.startFilesDrag(paths);

  /// What programs call a path of the device, or null when they can't reach
  /// it.
  String? pathFor(String path) => _compositor.pathFor?.call(path);

  /// The pointer is at ([x], [y]) in the window, in its pixels, and the
  /// mouse went [dx] and [dy] to get there. That's all that counts while the
  /// window holds the mouse, as it goes past any edge then.
  void pointerMove(double x, double y, {double dx = 0, double dy = 0}) =>
      _compositor._seat.move(this, x, y, dx, dy);

  /// A pointer button went down or up: [button] is a Linux button code,
  /// such as 0x110 for the left one.
  void pointerButton(int button, {required bool pressed}) =>
      _compositor._seat.button(this, button, pressed: pressed);

  /// The wheel or a two-finger drag scrolled by ([dx], [dy]) pixels.
  void scroll(double dx, double dy) => _compositor._seat.scroll(this, dx, dy);

  /// The pointer left the window.
  void pointerLeave() => _compositor._seat.leave(this);

  /// Whether the program takes fingers as touches, so lists scroll and
  /// gestures work; otherwise a finger is the pointer's left button.
  bool get takesTouch => _compositor._seat.takesTouch(this);

  /// Finger [id] went down at ([x], [y]) in the window, in its pixels.
  void touchDown(int id, double x, double y) =>
      _compositor._seat.touchDown(this, id, x, y);

  /// Finger [id] moved to ([x], [y]) in the window.
  void touchMove(int id, double x, double y) =>
      _compositor._seat.touchMove(id, x, y);

  /// Finger [id] lifted.
  void touchUp(int id) => _compositor._seat.touchUp(id);

  /// Otter took finger [id] for a gesture of its own.
  void touchCancel(int id) => _compositor._seat.touchCancel(id);

  /// Whether the program knows pens. To others a pen is a finger.
  bool get takesPen => _compositor._seat.pens.takenBy(this);

  /// The [pen] touched the window, as finger [id] for a drag.
  void penDown(int id, LinuxPen pen) =>
      _compositor._seat.pens.down(this, id, pen);

  /// The [pen] moved, over the window or pressed on it.
  void penMove(LinuxPen pen) => _compositor._seat.pens.move(this, pen);

  /// The [pen] was lifted.
  void penUp(LinuxPen pen) => _compositor._seat.pens.up(pen);

  /// Otter took the pen for a gesture of its own.
  void penCancel() => _compositor._seat.pens.leave();

  /// Gives the window the keyboard.
  void focus() {
    _compositor._seat.focus(this);
    _x?.focus();
  }

  /// A key went down or up: [key] is its Linux key code, such as 30 for A.
  void key(int key, {required bool pressed}) =>
      _compositor._seat.key(this, key, pressed: pressed);

  /// The window loses the keyboard: keys still down count as let go.
  void letGo() => _compositor._seat.letGo(this);

  /// Presses the keys that paste, once the program was told what's on the
  /// device's clipboard now.
  Future<void> paste() async {
    await _compositor.checkClipboard();
    if (closed) return;
    final keys = [
      linuxLeftControl,
      // Terminals give the program they run Ctrl + V.
      if (_terminal.hasMatch(appId)) linuxLeftShift,
      linuxV,
    ];
    for (final each in keys) {
      key(each, pressed: true);
    }
    for (final each in keys.reversed) {
      key(each, pressed: false);
    }
  }

  static final _terminal = RegExp(
    r'(term(inal)?|konsole|kitty|alacritty|foot|ghostty|tilix)$',
    caseSensitive: false,
  );

  /// Presses the keys that type [text] in Otter's layout; characters with
  /// no key, such as Chinese ones, are left out.
  void type(String text) {
    for (final character in text.runes) {
      final typed = linuxKeyFor(character);
      if (typed == null) continue;
      if (typed.shift) key(linuxLeftShift, pressed: true);
      key(typed.code, pressed: true);
      key(typed.code, pressed: false);
      if (typed.shift) key(linuxLeftShift, pressed: false);
    }
  }

  void _changed() => notifyListeners();

  /// Whether anybody sees the window. While nobody does, its program is told
  /// to draw only once a [_glance]: one that waits for its turn to draw
  /// would do nothing else either, such as close.
  bool get visible => _visible;
  bool _visible = true;
  set visible(bool value) {
    _visible = value;
    if (value) _drawOn();
    _compositor._checkAwake();
  }

  static const _glance = Duration(seconds: 1);

  /// What tells the program to draw, while nobody sees the window.
  final _held = <void Function()>[];
  Timer? _glancing;

  /// Runs [callback], which has the program draw its next picture, with the
  /// screen's next frame, or later while nobody sees the window.
  void _nextFrame(void Function() callback) {
    if (_visible) {
      _compositor.nextFrame(callback);
      return;
    }
    _held.add(callback);
    _glancing ??= Timer(_glance, _drawOn);
  }

  void _drawOn() {
    _glancing?.cancel();
    _glancing = null;
    final held = [..._held];
    _held.clear();
    held.forEach(_compositor.nextFrame);
  }

  @override
  void dispose() {
    _glancing?.cancel();
    _held.clear();
    super.dispose();
  }
}

/// What a program asks of its window from a title bar of its own.
sealed class LinuxWindowRequest {
  const LinuxWindowRequest();
}

/// Move the window with the pointer that is down.
final class LinuxWindowMove extends LinuxWindowRequest {
  const LinuxWindowMove();
}

/// Size the window from the edge or corner [horizontal], [vertical], each
/// -1, 0 or 1, with the pointer that is down.
final class LinuxWindowResize extends LinuxWindowRequest {
  const LinuxWindowResize(this.horizontal, this.vertical);
  final int horizontal, vertical;
}

/// Maximize the window, or with [maximized] false, let it float again.
final class LinuxWindowMaximize extends LinuxWindowRequest {
  const LinuxWindowMaximize({required this.maximized});
  final bool maximized;
}

/// Have room for the size the program chose itself, [width] × [height]
/// points.
final class LinuxWindowGrow extends LinuxWindowRequest {
  const LinuxWindowGrow(this.width, this.height);
  final double width, height;
}

/// Minimize the window.
final class LinuxWindowMinimize extends LinuxWindowRequest {
  const LinuxWindowMinimize();
}

/// Show the window's menu, as a right click on a header bar does.
final class LinuxWindowMenu extends LinuxWindowRequest {
  const LinuxWindowMenu();
}

/// To bring the window forward and give it the focus.
final class LinuxWindowActivate extends LinuxWindowRequest {
  const LinuxWindowActivate();
}

/// One picture of a window: its size and its pixels, four bytes each, in
/// the buffer's own format. A texture that shows the picture by itself has
/// the pixels instead.
typedef LinuxFrame = ({int width, int height, int format, Uint8List? pixels});

/// Otter's Wayland compositor: the globals it offers, the surfaces and
/// windows of each program, and their pictures.
///
/// Each committed buffer is copied, at once or by a texture soon after, and
/// released, so the program can draw the next one.
class LinuxCompositor extends ChangeNotifier {
  /// A compositor offering its globals on [server]. [keymap] is an XKB
  /// keymap file, ending in a zero byte, that keyboards are given. [log]
  /// hears what programs do, for debugging; never their pixels or keys.
  LinuxCompositor(
    this.server, {
    this.keymap,
    this.clipboard,
    this.textures,
    this.log,
  }) {
    _seat = _Seat(this);
    _selection = _Selection(this);
    shm = Shm(server);
    server
      ..addGlobal(WlCompositor.iface, 6, (resource) {
        (resource as WlCompositor).handler = _CompositorHandler(this);
      })
      ..addGlobal(WlSubcompositor.iface, 1, (resource) {
        (resource as WlSubcompositor).handler = _SubcompositorHandler();
      })
      ..addGlobal(WpViewporter.iface, 1, (resource) {
        (resource as WpViewporter).handler = _ViewporterHandler();
      })
      ..addGlobal(WpFractionalScaleManagerV1.iface, 1, (resource) {
        (resource as WpFractionalScaleManagerV1).handler =
            _FractionalScaleManagerHandler(this);
      })
      ..addGlobal(XdgWmBase.iface, 6, (resource) {
        (resource as XdgWmBase).handler = _WmBaseHandler(this);
      })
      ..addGlobal(WlSeat.iface, 7, (resource) {
        final seat = resource as WlSeat
          ..handler = _SeatHandler(_seat)
          ..sendCapabilities(
            WlSeatCapability.pointer |
                WlSeatCapability.touch |
                (keymap == null ? 0 : WlSeatCapability.keyboard),
          );
        if (seat.version >= 2) {
          seat.sendName('seat0');
        }
      })
      // The clipboard and drag and drop, offered so toolkits that wait for
      // it before taking the seat (GTK does) start; selections stay inside
      // each program for now.
      ..addGlobal(WlDataDeviceManager.iface, 3, (resource) {
        (resource as WlDataDeviceManager).handler = _DataDeviceManagerHandler(
          _selection,
        );
      })
      // Before v3, so Qt 6 takes it at once and never makes the other.
      ..addGlobal(ZwpTextInputManagerV2.iface, 1, (resource) {
        (resource as ZwpTextInputManagerV2).handler =
            _TextInputManagerV2Handler(this);
      })
      ..addGlobal(ZwpTextInputManagerV3.iface, 1, (resource) {
        (resource as ZwpTextInputManagerV3).handler = _TextInputManagerHandler(
          this,
        );
      })
      ..addGlobal(ZxdgDecorationManagerV1.iface, 1, (resource) {
        (resource as ZxdgDecorationManagerV1).handler =
            _DecorationManagerHandler();
      })
      ..addGlobal(KdeDecorationManager.iface, 1, (resource) {
        (resource as KdeDecorationManager)
          ..onCreate = _kdeDecoration
          ..sendDefaultMode(KdeDecorationMode.server);
      })
      ..addGlobal(XdgWmDialogV1.iface, 1, (resource) {
        (resource as XdgWmDialogV1).handler = _WmDialogHandler();
      })
      ..addGlobal(ZwpPointerConstraintsV1.iface, 1, (resource) {
        (resource as ZwpPointerConstraintsV1).handler =
            _PointerConstraintsHandler(_seat.holds);
      })
      ..addGlobal(ZwpRelativePointerManagerV1.iface, 1, (resource) {
        (resource as ZwpRelativePointerManagerV1).handler =
            _RelativePointerManagerHandler(_seat.holds);
      })
      ..addGlobal(ZwpIdleInhibitManagerV1.iface, 1, (resource) {
        (resource as ZwpIdleInhibitManagerV1).handler =
            _IdleInhibitManagerHandler(this);
      })
      ..addGlobal(XdgActivationV1.iface, 1, (resource) {
        (resource as XdgActivationV1).handler = _ActivationHandler(_activation);
      })
      ..addGlobal(XwaylandShellV1.iface, 1, (resource) {
        (resource as XwaylandShellV1).handler = _XwaylandShellHandler(this);
        // Only Xwayland asks for this.
        _xwayland = resource.client;
        if (_sharpX) _sendModes();
      })
      ..addGlobal(ZxdgOutputManagerV1.iface, 3, (resource) {
        (resource as ZxdgOutputManagerV1).handler = _XdgOutputManagerHandler(
          this,
        );
      })
      ..addGlobal(ZwpTabletManagerV2.iface, 1, (resource) {
        (resource as ZwpTabletManagerV2).handler = _TabletManagerHandler(
          _seat.pens,
        );
      })
      ..addGlobal(WpCursorShapeManagerV1.iface, 2, (resource) {
        (resource as WpCursorShapeManagerV1).handler =
            _CursorShapeManagerHandler(_seat);
      })
      ..addGlobal(WlOutput.iface, 4, (resource) {
        final output = resource as WlOutput;
        final list = _outputs.putIfAbsent(output.client, () => []);
        list.add(output);
        output
          ..onDestroy(() => list.remove(output))
          ..handler = _OutputHandler()
          ..sendGeometry(
            0,
            0,
            0,
            0,
            WlOutputSubpixel.unknown,
            'Otter',
            'Desktop',
            WlOutputTransform.normal,
          )
          ..sendMode(
            WlOutputMode.current,
            outputSize.width,
            outputSize.height,
            60000,
          );
        if (output.version >= 2) {
          output.sendScale(_scale);
        }
        if (output.version >= 4) {
          output
            ..sendName('OTTER-1')
            ..sendDescription('Otter desktop');
        }
        if (output.version >= 2) {
          output.sendDone();
        }
      });
    server.onClient.listen((client) {
      log?.call('client connected');
      client.done.then((_) => log?.call('client left'));
    });
  }

  /// The protocol side.
  final WaylandServer server;

  /// Shared-memory buffers.
  late final Shm shm;

  /// Makes the textures that show pictures, or null to have them go through
  /// Dart.
  final PictureTextures? textures;

  /// Hears what programs do, and every 5 s while pictures come, what
  /// they cost.
  final void Function(String message)? log;

  int _pictures = 0, _copying = 0, _bytes = 0, _lastPicture = 0;
  final _pictureClock = Stopwatch();

  /// Counts a picture copied in [micros] microseconds, for [log].
  void _countPicture(int micros, int bytes) {
    if (log == null) return;
    final now = _pictureClock.elapsedMilliseconds;
    // A pause starts a new count, so idle time doesn't lower the rate.
    if (!_pictureClock.isRunning || now - _lastPicture > 1000) {
      _pictureClock
        ..reset()
        ..start();
      _pictures = _copying = _bytes = 0;
    }
    _lastPicture = _pictureClock.elapsedMilliseconds;
    _pictures += 1;
    _copying += micros;
    _bytes += bytes;
    if (_lastPicture < 5000) return;
    final rate = _pictures * 1000 / _lastPicture;
    log?.call(
      'pictures: ${rate.toStringAsFixed(1)} a second, '
      '${(_bytes / _pictures / 1e6).toStringAsFixed(2)} MB read each, '
      'copied in ${(_copying / _pictures / 1000).toStringAsFixed(2)} ms',
    );
    _pictureClock.reset();
    _lastPicture = 0;
    _pictures = _copying = _bytes = 0;
  }

  /// The XKB keymap file keyboards are given, or null for no keyboard.
  final File? keymap;

  /// The device's clipboard, which programs copy to and paste from; null
  /// to keep what they copy among themselves.
  final SharedClipboard? clipboard;

  /// What programs call a path of the device, or null when they can't reach
  /// it. Without it, no files can be dropped on them.
  String? Function(String path)? pathFor;

  /// Something may have been copied while the person was in another app.
  Future<void> checkClipboard() =>
      _xwm?._clipboard.own() ?? _selection.refresh();

  late final _activation = _Activation(this);

  /// A token that lets a program bring one of its windows forward, once and
  /// soon, for what the person did in Otter, such as opening a notification.
  /// A program that doesn't know what to do with it asks for one of its own,
  /// and gets a good one if it's the next to ask.
  String activationToken() => _activation.invite();

  @override
  void dispose() {
    _activation.dispose();
    _seat.pens.dispose();
    super.dispose();
  }

  late final _Seat _seat;
  late final _Selection _selection;

  final _outputs = <Client, List<WlOutput>>{};
  final _textInputs = <Client, List<_TextInput>>{};
  final _fractions = <WpFractionalScaleV1>[];
  int _scale = 1;
  int _preferredScale = 120;

  List<WlOutput> _outputsOf(Client client) => _outputs[client] ?? const [];

  /// The most screen pixels per point programs are asked to draw. More is
  /// sharper and costs more: their pictures are drawn in software and
  /// copied.
  double maxScale = 2;

  /// The screen's pixels per point, which programs draw for: whole times
  /// for `wl_output.scale`, and in 120ths for fractional scaling.
  double get pixelRatio => _preferredScale / 120;

  set pixelRatio(double ratio) {
    final capped = ratio.clamp(1, maxScale).toDouble();
    final scale = capped.round();
    final preferred = (capped * 120).round();
    if (preferred != _preferredScale) {
      _preferredScale = preferred;
      for (final fraction in _fractions) {
        fraction.sendPreferredScale(preferred);
      }
      if (_sharpX) _xScaleChanged();
    }
    if (scale == _scale) return;
    _scale = scale;
    // The screen's pixels change with the scale; its points don't.
    final size = outputSize;
    for (final output in _outputs.values.expand((list) => list)) {
      output.sendMode(WlOutputMode.current, size.width, size.height, 60000);
      if (output.version >= 2) {
        output
          ..sendScale(scale)
          ..sendDone();
      }
    }
  }

  /// Whether X programs draw for the screen's pixels, as Wayland ones do.
  /// X has no way to tell each program a scale: they're told how dense the
  /// screen is, and one that doesn't look at that draws itself small.
  bool get sharpX => _sharpX;
  bool _sharpX = false;
  set sharpX(bool value) {
    if (value == _sharpX) return;
    _sharpX = value;
    _xScaleChanged();
  }

  /// The X screen's pixels per point.
  double get xScale => _sharpX ? pixelRatio : 1;

  /// Xwayland's connection, whose screen is in the X screen's pixels.
  Client? _xwayland;

  void _xScaleChanged() {
    _sendModes();
    _xwm?._scaleChanged();
  }

  /// The desktop's size in points, which programs are told is their
  /// screen's, so their menus and dialogs fit it.
  ({double width, double height}) get screen => _screen;
  ({double width, double height}) _screen = (width: 1280, height: 800);
  set screen(({double width, double height}) value) {
    if (value == _screen) return;
    _screen = value;
    _sendModes();
  }

  /// The screen's size in pixels, at the whole scale programs are told.
  ({int width, int height}) get outputSize => (
    width: (_screen.width * _scale).round(),
    height: (_screen.height * _scale).round(),
  );

  void _sendModes() {
    final size = outputSize;
    for (final output in _outputs.values.expand((list) => list)) {
      output.sendMode(WlOutputMode.current, size.width, size.height, 60000);
    }
    for (final xdg in _xdgOutputs) {
      _sendXdgOutput(xdg, null);
    }
    for (final output in _outputs.values.expand((list) => list)) {
      if (output.version >= 2) output.sendDone();
    }
  }

  final _xdgOutputs = <ZxdgOutputV1>[];

  /// Tells [xdg] the screen's size in points, which Xwayland makes its own.
  /// [output] gets the `done` that follows, for version 3 and up.
  void _sendXdgOutput(ZxdgOutputV1 xdg, WlOutput? output) {
    final scale = xdg.client == _xwayland ? xScale : 1;
    xdg
      ..sendLogicalPosition(0, 0)
      ..sendLogicalSize(
        (_screen.width * scale).round(),
        (_screen.height * scale).round(),
      );
    if (output != null && xdg.version >= 2) {
      xdg
        ..sendName('OTTER-1')
        ..sendDescription('Otter');
    }
    if (xdg.version < 3) {
      xdg.sendDone();
    } else if (output != null && output.version >= 2) {
      output.sendDone();
    }
  }

  /// The X window manager, while one runs.
  LinuxXwm? _xwm;
  LinuxXwm? get xwm => _xwm;

  /// Manages the windows of the Xwayland server at the other end of [x],
  /// so X programs show as windows.
  Future<LinuxXwm> manageX(X11Connection x) => LinuxXwm.start(this, x);

  /// Calls back when the screen shows its next frame, so programs draw no
  /// faster than it does. By default, at once.
  void Function(void Function() callback) nextFrame = (callback) => callback();

  final _windows = <LinuxWindow>[];

  /// Every window programs have open, oldest first.
  List<LinuxWindow> get windows => List.unmodifiable(_windows);

  /// The parts of windows whose programs want the screen on, by their wish.
  final _inhibitors = <ZwpIdleInhibitorV1, LinuxSurface>{};

  /// Whether a program asks for it without saying for which window, as over
  /// D-Bus. It counts while the person sees any.
  bool get asksAwake => _asksAwake;
  bool _asksAwake = false;
  set asksAwake(bool value) {
    _asksAwake = value;
    _checkAwake();
  }

  /// Whether a game turns its view with the mouse now, so that only how far
  /// it moves counts.
  ValueListenable<bool> get mouseHeld => _seat.holds.held;

  /// Whether the screen should stay on although nobody touches it, as for a
  /// video: a program whose window shows asks for it.
  ValueListenable<bool> get keepsAwake => _keepsAwake;
  final _keepsAwake = ValueNotifier(false);

  void _checkAwake() {
    bool shows(LinuxWindow? window) =>
        window != null && window.visible && _windows.contains(window);
    _keepsAwake.value =
        (_asksAwake && _windows.any(shows)) ||
        _inhibitors.values.any((surface) => shows(surface._shownIn));
  }

  void _addWindow(LinuxWindow window) {
    _windows.add(window);
    _checkAwake();
    log?.call('window opened');
    notifyListeners();
  }

  void _removeWindow(LinuxWindow window) {
    _seat.forget(window);
    for (final child in _windows) {
      if (child.parent == window) child.parent = window.parent;
    }
    if (_windows.remove(window)) {
      log?.call('window closed after ${window.frames} pictures');
      window.dispose();
      _checkAwake();
      notifyListeners();
    }
  }
}

class _CompositorHandler extends WlCompositorHandler {
  _CompositorHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void createSurface(WlCompositor resource, WlSurface id) {
    final surface = LinuxSurface._(compositor, id);
    id
      ..handler = _SurfaceHandler(surface)
      ..onDestroy(surface._destroyed);
  }

  @override
  void createRegion(WlCompositor resource, WlRegion id) {
    id.handler = _RegionHandler();
  }
}

class _OutputHandler extends WlOutputHandler {}

class _WmBaseHandler extends XdgWmBaseHandler {
  _WmBaseHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void createPositioner(XdgWmBase resource, XdgPositioner id) {
    id.handler = _PositionerHandler();
  }

  @override
  void getXdgSurface(XdgWmBase resource, XdgSurface id, WlSurface surface) {
    final state = _surfaceOf(surface);
    if (state._role != null) {
      resource.postError(XdgWmBaseError.role, 'the surface has a role');
      return;
    }
    state._role = 'xdg';
    id.handler = _XdgSurfaceHandler(state, resource);
  }
}

class _PositionerHandler extends XdgPositionerHandler {
  final rules = PopupRules();

  @override
  void setSize(XdgPositioner resource, int width, int height) {
    if (width <= 0 || height <= 0) {
      resource.postError(XdgPositionerError.invalidInput, 'a bad size');
      return;
    }
    rules
      ..width = width
      ..height = height;
  }

  @override
  void setAnchorRect(
    XdgPositioner resource,
    int x,
    int y,
    int width,
    int height,
  ) {
    if (width < 0 || height < 0) {
      resource.postError(XdgPositionerError.invalidInput, 'a bad anchor');
      return;
    }
    // An empty anchor rectangle is allowed; it anchors at a point.
    rules.anchorRect = (
      x: x,
      y: y,
      width: width == 0 ? 1 : width,
      height: height == 0 ? 1 : height,
    );
  }

  @override
  void setAnchor(XdgPositioner resource, int anchor) => rules.anchor = anchor;

  @override
  void setGravity(XdgPositioner resource, int gravity) =>
      rules.gravity = gravity;

  @override
  void setConstraintAdjustment(
    XdgPositioner resource,
    int constraintAdjustment,
  ) => rules.adjustment = constraintAdjustment;

  @override
  void setOffset(XdgPositioner resource, int x, int y) {
    rules
      ..offsetX = x
      ..offsetY = y;
  }
}

class _XdgSurfaceHandler extends XdgSurfaceHandler {
  _XdgSurfaceHandler(this.surface, this.wmBase);
  final LinuxSurface surface;
  final XdgWmBase wmBase;

  @override
  void ackConfigure(XdgSurface resource, int serial) {
    final window = surface._window;
    if (window != null && serial == window._asking) window._asking = null;
  }

  @override
  void setWindowGeometry(
    XdgSurface resource,
    int x,
    int y,
    int width,
    int height,
  ) {
    if (width <= 0 || height <= 0) {
      resource.postError(
        XdgSurfaceError.invalidSize,
        'a window geometry of ${width}x$height',
      );
      return;
    }
    surface._pendingGeometry = (x: x, y: y, width: width, height: height);
  }

  @override
  void getPopup(
    XdgSurface resource,
    XdgPopup id,
    XdgSurface? parent,
    XdgPositioner positioner,
  ) => _openPopup(wmBase, surface, resource, id, parent, positioner);

  @override
  void getToplevel(XdgSurface resource, XdgToplevel id) {
    final compositor = surface._compositor;
    final window = LinuxWindow._(compositor, id, resource, surface);
    id
      ..handler = _ToplevelHandler(window)
      ..onDestroy(() {
        surface
          .._window = null
          .._onCommit = null;
        compositor._removeWindow(window);
      });
    surface._window = window;
    // The first commit, before any buffer, asks for the first configure.
    // By then the program has given its title and app id, so the window
    // is announced with them.
    surface._onCommit = () {
      if (!window._configured) {
        window
          .._drawsFrame = window._saidItDraws
          .._configure();
        compositor._addWindow(window);
        return;
      }
      if (!window._drawsFrame) return;
      final placed =
          surface.geometry != null || surface._pendingGeometry != null;
      final bare = !placed && (window._bare || surface._buffer != null);
      if (bare == window._bare) return;
      window
        .._bare = bare
        .._changed();
    };
  }
}

class _WmDialogHandler extends XdgWmDialogV1Handler {
  @override
  void getXdgDialog(
    XdgWmDialogV1 resource,
    XdgDialogV1 id,
    XdgToplevel toplevel,
  ) {
    final handler = toplevel.handler;
    if (handler is! _ToplevelHandler) return;
    final window = handler.window;
    if (window._dialog != null) {
      resource.client.postError(
        resource,
        XdgWmDialogV1Error.alreadyUsed,
        'the toplevel already has a dialog object',
      );
      return;
    }
    window._dialog = id;
    id
      ..handler = _DialogHandler(window)
      ..onDestroy(() {
        window._dialog = null;
        _DialogHandler.mark(window, modal: false);
      });
  }
}

class _DialogHandler extends XdgDialogV1Handler {
  _DialogHandler(this.window);
  final LinuxWindow window;

  static void mark(LinuxWindow window, {required bool modal}) {
    if (window.modal == modal || window.closed) return;
    window.modal = modal;
    window._changed();
  }

  @override
  void setModal(XdgDialogV1 resource) => mark(window, modal: true);

  @override
  void unsetModal(XdgDialogV1 resource) => mark(window, modal: false);
}

/// Otter draws the frame of programs that ask, unless they would rather
/// draw it.
class _DecorationManagerHandler extends ZxdgDecorationManagerV1Handler {
  @override
  void getToplevelDecoration(
    ZxdgDecorationManagerV1 resource,
    ZxdgToplevelDecorationV1 id,
    XdgToplevel toplevel,
  ) {
    final handler = toplevel.handler;
    if (handler is! _ToplevelHandler) return;
    final window = handler.window;
    if (window._decoration != null) {
      resource.client.postError(
        id,
        ZxdgToplevelDecorationV1Error.alreadyConstructed,
        'the toplevel already has a decoration object',
      );
      return;
    }
    window._decoration = id;
    id
      ..handler = _DecorationHandler(window)
      ..onDestroy(() => window._decoration = null);
    _DecorationHandler.answer(window, own: false);
  }
}

/// Hears in KDE's way who draws a window's title bar. GTK says it for each
/// window, just after it made it: itself when it has a header bar, and the
/// desktop when it's a plain one.
void _kdeDecoration(KdeDecoration id, WlSurface resource) {
  final handler = resource.handler;
  if (handler is! _SurfaceHandler) return;
  final surface = handler.surface;
  id.onRequestMode = (mode) {
    surface._drawsTitleBar = mode != KdeDecorationMode.server;
    id.sendMode(mode);
    final window = surface._window;
    if (window == null || !window._configured || window.closed) return;
    final draws = window._saidItDraws;
    if (draws == window._drawsFrame) return;
    window
      .._drawsFrame = draws
      .._changed();
  };
}

class _DecorationHandler extends ZxdgToplevelDecorationV1Handler {
  _DecorationHandler(this.window);
  final LinuxWindow window;

  /// The program's [own] frame or Otter's; a configure of the window
  /// follows, as the protocol asks, once it has had its first.
  static void answer(LinuxWindow window, {required bool own}) {
    final decoration = window._decoration;
    if (decoration == null || window.closed) return;
    final changed = own != window._wantsFrame;
    window._wantsFrame = own;
    decoration.sendConfigure(
      own
          ? ZxdgToplevelDecorationV1Mode.clientSide
          : ZxdgToplevelDecorationV1Mode.serverSide,
    );
    if (!window._configured) return;
    window._configure();
    if (!changed) return;
    window
      .._drawsFrame = own
      .._changed();
  }

  @override
  void setMode(ZxdgToplevelDecorationV1 resource, int mode) {
    if (mode != ZxdgToplevelDecorationV1Mode.clientSide &&
        mode != ZxdgToplevelDecorationV1Mode.serverSide) {
      resource.client.postError(
        resource,
        ZxdgToplevelDecorationV1Error.invalidMode,
        'no decoration mode $mode',
      );
      return;
    }
    answer(window, own: mode == ZxdgToplevelDecorationV1Mode.clientSide);
  }

  @override
  void unsetMode(ZxdgToplevelDecorationV1 resource) =>
      answer(window, own: false);
}

/// A window's largest size, with 0 for no limit. GTK gives Firefox a limit
/// no screen reaches, a little below the largest picture the graphics chip
/// can draw, which is 4096 pixels at the least: that's none.
({int width, int height}) _limited(int width, int height) {
  int limit(int size) => size < 4000 ? size : 0;
  return (width: limit(width), height: limit(height));
}

class _ToplevelHandler extends XdgToplevelHandler {
  _ToplevelHandler(this.window);
  final LinuxWindow window;

  @override
  void setTitle(XdgToplevel resource, String title) {
    window.title = title;
    window._changed();
  }

  @override
  void setParent(XdgToplevel resource, XdgToplevel? parent) {
    final handler = parent?.handler;
    window.parent = handler is _ToplevelHandler ? handler.window : null;
    window._changed();
  }

  @override
  void setMaxSize(XdgToplevel resource, int width, int height) {
    window.maxSize = _limited(width, height);
    window._changed();
  }

  @override
  void setMinSize(XdgToplevel resource, int width, int height) {
    window
      ..minSize = (width: width, height: height)
      .._ask();
    window._changed();
  }

  @override
  void setAppId(XdgToplevel resource, String appId) {
    window.appId = appId;
    window._changed();
  }

  void _ask(LinuxWindowRequest request) => window.onRequest?.call(request);

  @override
  void move(XdgToplevel resource, WlSeat seat, int serial) =>
      _ask(const LinuxWindowMove());

  @override
  void resize(XdgToplevel resource, WlSeat seat, int serial, int edges) {
    int side(int low, int high) => edges & high == high
        ? 1
        : edges & low == low
        ? -1
        : 0;
    final horizontal = side(
      XdgToplevelResizeEdge.left,
      XdgToplevelResizeEdge.right,
    );
    final vertical = side(
      XdgToplevelResizeEdge.top,
      XdgToplevelResizeEdge.bottom,
    );
    if (horizontal == 0 && vertical == 0) return;
    _ask(LinuxWindowResize(horizontal, vertical));
  }

  // The program learns the outcome from the next configure, as Otter
  // places the window.
  @override
  void setMaximized(XdgToplevel resource) =>
      _ask(const LinuxWindowMaximize(maximized: true));

  @override
  void unsetMaximized(XdgToplevel resource) =>
      _ask(const LinuxWindowMaximize(maximized: false));

  @override
  void setMinimized(XdgToplevel resource) => _ask(const LinuxWindowMinimize());

  @override
  void showWindowMenu(
    XdgToplevel resource,
    WlSeat seat,
    int serial,
    int x,
    int y,
  ) => _ask(const LinuxWindowMenu());
}
