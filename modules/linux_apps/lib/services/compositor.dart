import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:wayland_server/wayland_server.dart';

/// A Linux program's window: an `xdg_toplevel`, with the last picture it
/// drew.
class LinuxWindow extends ChangeNotifier {
  LinuxWindow._(this._compositor, this._toplevel, this._surface, this._wl);

  final LinuxCompositor _compositor;
  final XdgToplevel _toplevel;
  final XdgSurface _surface;
  final WlSurface _wl;

  /// The size last asked of the program, or null while it picks its own.
  ({int width, int height})? size;

  /// The part of its pictures the program calls the window, leaving out
  /// shadows it draws around it; null when that's the whole picture.
  ({int x, int y, int width, int height})? geometry;

  /// The window's title, as the program sets it.
  String title = '';

  /// The program's id, such as `org.gnome.TextEditor`, matching its
  /// `.desktop` file.
  String appId = '';

  /// The last picture the program committed, or null before the first.
  LinuxFrame? frame;

  /// How many pictures it has committed.
  int frames = 0;

  /// The client the window belongs to.
  Client get client => _toplevel.client;

  /// Whether the program has closed the window.
  bool get closed => _toplevel.destroyed;

  /// Asks the program to close the window, as its close button does. It
  /// may ask first about unsaved work, or refuse.
  void close() {
    if (!closed) {
      _toplevel.sendClose();
    }
  }

  /// Asks the program to draw the window [width] × [height], in its own
  /// pixels.
  void resize(int width, int height) {
    if (closed || size == (width: width, height: height)) {
      return;
    }
    size = (width: width, height: height);
    _configure();
  }

  void _configure() {
    final asked = size;
    _toplevel.sendConfigure(
      asked?.width ?? 0,
      asked?.height ?? 0,
      Uint8List(0),
    );
    _surface.sendConfigure(_surface.client.server.nextSerial());
  }

  /// The pointer is at ([x], [y]) in the window, in its pixels.
  void pointerMove(double x, double y) => _compositor._seat.move(this, x, y);

  /// A pointer button went down or up: [button] is a Linux button code,
  /// such as 0x110 for the left one.
  void pointerButton(int button, {required bool pressed}) =>
      _compositor._seat.button(this, button, pressed: pressed);

  /// The wheel or a two-finger drag scrolled by ([dx], [dy]) pixels.
  void scroll(double dx, double dy) => _compositor._seat.scroll(this, dx, dy);

  /// The pointer left the window.
  void pointerLeave() => _compositor._seat.leave(this);

  /// Gives the window the keyboard.
  void focus() => _compositor._seat.focus(this);

  /// A key went down or up: [key] is its Linux key code, such as 30 for A.
  void key(int key, {required bool pressed}) =>
      _compositor._seat.key(this, key, pressed: pressed);

  void _changed() => notifyListeners();
}

/// One picture of a window: its size and its pixels, four bytes each, in
/// the buffer's own format.
typedef LinuxFrame = ({int width, int height, int format, Uint8List pixels});

/// Otter's Wayland compositor: the globals it offers, the surfaces and
/// windows of each program, and their pictures.
///
/// Each committed buffer is copied at once and released, so the program
/// can draw the next one.
class LinuxCompositor extends ChangeNotifier {
  /// A compositor offering its globals on [server]. [keymap] is an XKB
  /// keymap file, ending in a zero byte, that keyboards are given. [log]
  /// hears what programs do, for debugging; never their pixels or keys.
  LinuxCompositor(this.server, {this.keymap, this.log}) {
    _seat = _Seat(this);
    shm = Shm(server);
    server
      ..addGlobal(WlCompositor.iface, 6, (resource) {
        (resource as WlCompositor).handler = _CompositorHandler(this);
      })
      ..addGlobal(XdgWmBase.iface, 6, (resource) {
        (resource as XdgWmBase).handler = _WmBaseHandler(this);
      })
      ..addGlobal(WlSeat.iface, 7, (resource) {
        final seat = resource as WlSeat
          ..handler = _SeatHandler(_seat)
          ..sendCapabilities(
            WlSeatCapability.pointer |
                (keymap == null ? 0 : WlSeatCapability.keyboard),
          );
        if (seat.version >= 2) {
          seat.sendName('seat0');
        }
      })
      ..addGlobal(WlOutput.iface, 4, (resource) {
        final output = resource as WlOutput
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
          output.sendScale(1);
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

  /// Hears what programs do.
  final void Function(String message)? log;

  /// The XKB keymap file keyboards are given, or null for no keyboard.
  final File? keymap;

  late final _Seat _seat;

  /// The size programs are told the screen is, in pixels.
  ({int width, int height}) outputSize = (width: 1280, height: 800);

  /// Calls back when the screen shows its next frame, so programs draw no
  /// faster than it does. By default, at once.
  void Function(void Function() callback) nextFrame = (callback) => callback();

  final _windows = <LinuxWindow>[];

  /// Every window programs have open, oldest first.
  List<LinuxWindow> get windows => List.unmodifiable(_windows);

  void _addWindow(LinuxWindow window) {
    _windows.add(window);
    log?.call('window opened');
    notifyListeners();
  }

  void _removeWindow(LinuxWindow window) {
    _seat.forget(window);
    if (_windows.remove(window)) {
      log?.call('window closed after ${window.frames} pictures');
      window.dispose();
      notifyListeners();
    }
  }
}

/// What a surface is, once the program gives it a role.
class _Surface {
  _Surface(this.compositor);
  final LinuxCompositor compositor;

  WlBuffer? pending;
  bool attached = false;
  final callbacks = <WlCallback>[];

  /// Runs on each commit, before the buffer is taken, for the role.
  void Function()? onCommit;

  /// The window geometry set since the last commit, applied by it.
  ({int x, int y, int width, int height})? pendingGeometry;

  /// The window showing this surface, once it's a toplevel.
  LinuxWindow? window;
}

class _CompositorHandler extends WlCompositorHandler {
  _CompositorHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void createSurface(WlCompositor resource, WlSurface id) {
    id.handler = _SurfaceHandler(_Surface(compositor));
  }

  @override
  void createRegion(WlCompositor resource, WlRegion id) {
    id.handler = _RegionHandler();
  }
}

class _RegionHandler extends WlRegionHandler {}

class _OutputHandler extends WlOutputHandler {}

class _SurfaceHandler extends WlSurfaceHandler {
  _SurfaceHandler(this.surface);
  final _Surface surface;

  @override
  void attach(WlSurface resource, WlBuffer? buffer, int x, int y) {
    surface
      ..pending = buffer
      ..attached = true;
  }

  @override
  void frame(WlSurface resource, WlCallback callback) {
    surface.callbacks.add(callback);
  }

  @override
  void commit(WlSurface resource) {
    surface.onCommit?.call();
    if (surface.pendingGeometry case final geometry?) {
      surface.pendingGeometry = null;
      surface.window?.geometry = geometry;
    }
    final buffer = surface.pending;
    surface
      ..pending = null
      ..attached = false;
    if (buffer != null && !buffer.destroyed) {
      final shm = Shm.of(buffer);
      final window = surface.window;
      if (shm != null && window != null) {
        window
          ..frame = (
            width: shm.width,
            height: shm.height,
            format: shm.format,
            pixels: shm.read(),
          )
          ..frames += 1;
        if (window.frames == 1) {
          surface.compositor.log?.call(
            'first picture, ${shm.width}x${shm.height}',
          );
        }
        window._changed();
      }
      buffer.sendRelease();
    }
    if (surface.callbacks.isEmpty) {
      return;
    }
    final callbacks = [...surface.callbacks];
    surface.callbacks.clear();
    surface.compositor.nextFrame(() {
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
}

class _WmBaseHandler extends XdgWmBaseHandler {
  _WmBaseHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void createPositioner(XdgWmBase resource, XdgPositioner id) {
    id.handler = _PositionerHandler();
  }

  @override
  void getXdgSurface(XdgWmBase resource, XdgSurface id, WlSurface surface) {
    final state = (surface.handler! as _SurfaceHandler).surface;
    id.handler = _XdgSurfaceHandler(state, surface);
  }
}

class _PositionerHandler extends XdgPositionerHandler {}

class _XdgSurfaceHandler extends XdgSurfaceHandler {
  _XdgSurfaceHandler(this.surface, this.wl);
  final _Surface surface;
  final WlSurface wl;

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
    surface.pendingGeometry = (x: x, y: y, width: width, height: height);
  }

  @override
  void getToplevel(XdgSurface resource, XdgToplevel id) {
    final window = LinuxWindow._(surface.compositor, id, resource, wl);
    id
      ..handler = _ToplevelHandler(window)
      ..onDestroy(() => surface.compositor._removeWindow(window));
    surface.window = window;
    var configured = false;
    // The first commit, before any buffer, asks for the first configure.
    surface.onCommit = () {
      if (configured) {
        return;
      }
      configured = true;
      window._configure();
    };
    surface.compositor._addWindow(window);
  }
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
  void setAppId(XdgToplevel resource, String appId) {
    window.appId = appId;
    window._changed();
  }
}

/// The pointer and keyboard: each program's devices, which window has
/// each, and the modifier keys held.
class _Seat {
  _Seat(this.compositor);
  final LinuxCompositor compositor;

  final _pointers = <Client, List<WlPointer>>{};
  final _keyboards = <Client, List<WlKeyboard>>{};
  LinuxWindow? _pointed;
  LinuxWindow? _focused;
  final _held = <int>{};
  int _locked = 0;

  int get _time => DateTime.now().millisecondsSinceEpoch & 0xffffffff;
  int get _serial => compositor.server.nextSerial();

  void addPointer(WlPointer pointer) {
    final list = _pointers.putIfAbsent(pointer.client, () => []);
    list.add(pointer);
    pointer
      ..handler = _PointerHandler()
      ..onDestroy(() => list.remove(pointer));
  }

  void addKeyboard(WlKeyboard keyboard) {
    final list = _keyboards.putIfAbsent(keyboard.client, () => []);
    list.add(keyboard);
    keyboard
      ..handler = _KeyboardHandler()
      ..onDestroy(() => list.remove(keyboard));
    final file = compositor.keymap;
    if (file == null) {
      return;
    }
    // Each keyboard gets its own descriptor of the keymap, which it maps.
    final fd = Fd(file.openSync());
    keyboard.sendKeymap(WlKeyboardKeymapFormat.xkbV1, fd, file.lengthSync());
    fd.close();
    if (keyboard.version >= 4) {
      keyboard.sendRepeatInfo(25, 500);
    }
    if (_focused case final window? when window.client == keyboard.client) {
      _enterKeyboard(keyboard, window);
    }
  }

  List<WlPointer> _pointersOf(LinuxWindow window) =>
      _pointers[window.client] ?? const [];

  List<WlKeyboard> _keyboardsOf(LinuxWindow window) =>
      _keyboards[window.client] ?? const [];

  void move(LinuxWindow window, double x, double y) {
    if (window.closed) {
      return;
    }
    if (_pointed != window) {
      leave(_pointed);
      _pointed = window;
      final serial = _serial;
      for (final pointer in _pointersOf(window)) {
        pointer.sendEnter(serial, window._wl, x, y);
        _frame(pointer);
      }
    }
    final time = _time;
    for (final pointer in _pointersOf(window)) {
      pointer.sendMotion(time, x, y);
      _frame(pointer);
    }
  }

  void button(LinuxWindow window, int button, {required bool pressed}) {
    if (window.closed || _pointed != window) {
      return;
    }
    final serial = _serial;
    final time = _time;
    for (final pointer in _pointersOf(window)) {
      pointer.sendButton(
        serial,
        time,
        button,
        pressed ? WlPointerButtonState.pressed : WlPointerButtonState.released,
      );
      _frame(pointer);
    }
  }

  void scroll(LinuxWindow window, double dx, double dy) {
    if (window.closed || _pointed != window) {
      return;
    }
    final time = _time;
    for (final pointer in _pointersOf(window)) {
      if (dy != 0) {
        pointer.sendAxis(time, WlPointerAxis.verticalScroll, dy);
      }
      if (dx != 0) {
        pointer.sendAxis(time, WlPointerAxis.horizontalScroll, dx);
      }
      _frame(pointer);
    }
  }

  void leave(LinuxWindow? window) {
    if (window == null || _pointed != window) {
      return;
    }
    _pointed = null;
    if (window.closed) {
      return;
    }
    final serial = _serial;
    for (final pointer in _pointersOf(window)) {
      pointer.sendLeave(serial, window._wl);
      _frame(pointer);
    }
  }

  void focus(LinuxWindow window) {
    if (_focused == window || window.closed) {
      return;
    }
    if (_focused case final old? when !old.closed) {
      final serial = _serial;
      for (final keyboard in _keyboardsOf(old)) {
        keyboard.sendLeave(serial, old._wl);
      }
    }
    _focused = window;
    for (final keyboard in _keyboardsOf(window)) {
      _enterKeyboard(keyboard, window);
    }
  }

  void _enterKeyboard(WlKeyboard keyboard, LinuxWindow window) {
    keyboard.sendEnter(_serial, window._wl, Uint8List(0));
    _sendModifiers(keyboard);
  }

  void key(LinuxWindow window, int key, {required bool pressed}) {
    focus(window);
    final before = _modifiers;
    if (pressed) {
      _held.add(key);
      if (key == _capsLock) {
        _locked ^= _lockBit;
      }
    } else {
      _held.remove(key);
    }
    final serial = _serial;
    final time = _time;
    final changed = _modifiers != before || key == _capsLock;
    for (final keyboard in _keyboardsOf(window)) {
      keyboard.sendKey(
        serial,
        time,
        key,
        pressed ? WlKeyboardKeyState.pressed : WlKeyboardKeyState.released,
      );
      if (changed) {
        _sendModifiers(keyboard);
      }
    }
  }

  static const _capsLock = 58;
  static const _lockBit = 1 << 1;

  /// The modifier bits of the keys held, in the keymap's order: Shift,
  /// Lock, Control, Mod1 (Alt), Mod2, Mod3, Mod4 (Super), Mod5.
  int get _modifiers {
    var bits = 0;
    for (final key in _held) {
      bits |= switch (key) {
        42 || 54 => 1 << 0,
        29 || 97 => 1 << 2,
        56 || 100 => 1 << 3,
        125 || 126 => 1 << 6,
        _ => 0,
      };
    }
    return bits;
  }

  void _sendModifiers(WlKeyboard keyboard) =>
      keyboard.sendModifiers(_serial, _modifiers, 0, _locked, 0);

  void _frame(WlPointer pointer) {
    if (pointer.version >= 5) {
      pointer.sendFrame();
    }
  }

  void forget(LinuxWindow window) {
    if (_pointed == window) {
      _pointed = null;
    }
    if (_focused == window) {
      _focused = null;
    }
  }
}

class _SeatHandler extends WlSeatHandler {
  _SeatHandler(this.seat);
  final _Seat seat;

  @override
  void getPointer(WlSeat resource, WlPointer id) => seat.addPointer(id);

  @override
  void getKeyboard(WlSeat resource, WlKeyboard id) => seat.addKeyboard(id);
}

class _PointerHandler extends WlPointerHandler {}

class _KeyboardHandler extends WlKeyboardHandler {}
