import 'package:flutter/foundation.dart';
import 'package:wayland_server/wayland_server.dart';

/// A Linux program's window: an `xdg_toplevel`, with the last picture it
/// drew.
class LinuxWindow extends ChangeNotifier {
  LinuxWindow._(this._toplevel, this._surface);

  final XdgToplevel _toplevel;
  final XdgSurface _surface;

  /// The size last asked of the program, or null while it picks its own.
  ({int width, int height})? size;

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
  /// A compositor offering its globals on [server]. [log] hears what
  /// programs do, for debugging; never their pixels or text.
  LinuxCompositor(this.server, {this.log}) {
    shm = Shm(server);
    server
      ..addGlobal(WlCompositor.iface, 6, (resource) {
        (resource as WlCompositor).handler = _CompositorHandler(this);
      })
      ..addGlobal(XdgWmBase.iface, 6, (resource) {
        (resource as XdgWmBase).handler = _WmBaseHandler(this);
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
    id.handler = _XdgSurfaceHandler(state);
  }
}

class _PositionerHandler extends XdgPositionerHandler {}

class _XdgSurfaceHandler extends XdgSurfaceHandler {
  _XdgSurfaceHandler(this.surface);
  final _Surface surface;

  @override
  void getToplevel(XdgSurface resource, XdgToplevel id) {
    final window = LinuxWindow._(id, resource);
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
