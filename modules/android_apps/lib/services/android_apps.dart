import 'dart:async';
import 'dart:math' as math;

import 'package:fluffy_desktop_core/fluffy_desktop_core.dart';
import 'package:fluffy_game_controls/fluffy_game_controls.dart';
import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_android_apps/services/android_link.dart';
import 'package:otter_android_apps/services/app_window.dart';
import 'package:otter_android_apps/ui/android_window_view.dart';

/// The phone's apps as Otter apps. While the helper runs, each opens in an
/// Otter window with Otter's title bar. Without it they open on the phone's
/// own screen.
class AndroidApps implements ApplicationProvider {
  AndroidApps(this.link, {GameLayoutStore? layouts, this.filesFor})
    : _layouts = layouts ?? MemoryGameLayoutStore() {
    link
      ..onEnded = _ended
      ..onWants = _wants
      ..addListener(_changed);
  }

  final AndroidLink link;

  /// Keeps the controls of each game.
  final GameLayoutStore _layouts;

  /// Takes the controls of the game with this name out and in as files.
  final GameLayoutFiles Function(String game)? filesFor;

  DesktopController? _controller;
  final _open = <AppWindow, WindowId>{};
  Map<AppId, ({Application app, PhoneApp phone})>? _listed;
  final _icons = <String, Future<Uint8List?>>{};

  static const _prefix = 'android:';

  /// Whether [app] is one of these.
  static bool owns(AppId app) => app.value.startsWith(_prefix);

  /// Whether the mouse turns the view in a game. The pointer has to stay
  /// where it is then, and only its movements count.
  ValueListenable<bool> get mouseHeld => _mouseHeld;
  final _mouseHeld = ValueNotifier(false);

  void _checkMouse() =>
      _mouseHeld.value = _open.keys.any((shown) => shown.controls.looking);

  /// Closes Otter windows through [controller] from now on.
  void attach(DesktopController controller) => _controller = controller;

  Map<AppId, ({Application app, PhoneApp phone})> get _apps => _listed ??= {
    for (final phone in link.apps)
      AppId('$_prefix${phone.id}'): (
        // Android has one of each app, so opening it again brings its
        // window forward.
        app: Application(
          AppId('$_prefix${phone.id}'),
          phone.name,
          pinnedByDefault: false,
          restorable: false,
          source: 'Android',
          onOpen: link.connected
              ? null
              : () => unawaited(link.openOnPhone(phone.id)),
        ),
        phone: phone,
      ),
  };

  @override
  Iterable<Application> get applications => [
    for (final listed in _apps.values) listed.app,
  ];

  /// The icon of [app] as a PNG, read once.
  Future<Uint8List?> icon(AppId app) {
    final id = app.value.substring(_prefix.length);
    return _icons[id] ??= link.icon(id, _iconSize);
  }

  static const _iconSize = 144;

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    final listed = _apps[app];
    if (listed == null || !link.connected) {
      throw UnsupportedError('No Android app for $app');
    }
    // A game may have several activities, and one set of controls.
    final package = listed.phone.id.split('/').first;
    final shown = AppWindow(
      link,
      listed.phone,
      files: filesFor?.call(listed.phone.name),
      onControls: (layout) => unawaited(
        layout.isEmpty
            ? _layouts.delete(package)
            : _layouts.write(package, layout.encode()),
      ),
    );
    var content = Size.zero;
    // Where the window was when it last turned, before and after.
    (Bounds, Bounds)? last;
    shown
      ..onLeft = (() => _controller?.close(window))
      ..onTurn = () {
        final turned = _turn(window, content, last);
        if (turned != null) last = turned;
        return turned != null;
      };
    _open[shown] = window;
    shown.controls.addListener(_checkMouse);
    shown.controlsReady = _loadControls(package, shown);
    return WindowSurface(
      AndroidWindowView(window: shown),
      onSize: (size, ratio) {
        content = size;
        unawaited(shown.resize(size.width, size.height, ratio));
      },
      onDispose: () {
        _open.remove(shown);
        _checkMouse();
        shown.dispose();
      },
    );
  }

  Future<void> _loadControls(String package, AppWindow shown) async {
    final text = await _layouts.read(package);
    if (text == null || !_open.containsKey(shown)) return;
    if (GameLayout.decode(text) case final layout?) {
      shown.controls.load(layout);
    }
  }

  /// The app closed by itself, so its window goes too.
  void _ended(int display) {
    for (final MapEntry(key: shown, value: window) in _open.entries.toList()) {
      if (shown.picture?.display == display) _controller?.close(window);
    }
  }

  void _wants(int display, AppShape shape) {
    for (final shown in _open.keys.toList()) {
      if (shown.picture?.display == display) shown.wants(shape);
    }
  }

  /// Gives [id]'s [content] its height for its width, smaller where the
  /// desktop has no room. Gives where the window was before and after, or
  /// null when it can't turn. A window that turned from [last] gets that size
  /// back, and its place if nobody moved it.
  (Bounds, Bounds)? _turn(WindowId id, Size content, (Bounds, Bounds)? last) {
    final controller = _controller, window = controller?.getWindow(id);
    if (controller == null ||
        window == null ||
        window.placement != Placement.floating) {
      return null;
    }
    Size sizeOf(Bounds bounds) => Size(bounds.width, bounds.height);
    final now = window.bounds, frame = sizeOf(now) - content as Offset;
    if (last case (final before, final after)
        when sizeOf(after) == sizeOf(now)) {
      controller.fit(id, sizeOf(before));
      if (after == now) _putBack(controller, window, before);
    } else {
      final room = controller.workArea;
      final scale = [
        1.0,
        (room.width - frame.dx) / content.height,
        (room.height - frame.dy) / content.width,
      ].reduce(math.min);
      controller.fit(id, content.flipped * scale + frame);
    }
    final next = window.bounds, turned = sizeOf(next) - frame as Size;
    if (turned.width > turned.height != content.width > content.height) {
      return (now, next);
    }
    // Too small a window to have the other shape.
    controller.fit(id, sizeOf(now));
    _putBack(controller, window, now);
    return null;
  }

  static void _putBack(
    DesktopController controller,
    DesktopWindow window,
    Bounds to,
  ) => controller.move(
    window.id,
    Offset(to.x - window.bounds.x, to.y - window.bounds.y),
  );

  void _changed() {
    _listed = null;
    if (link.connected) return;
    for (final shown in _open.keys.toList()) {
      shown.helperEnded();
    }
  }

  void dispose() {
    link
      ..onEnded = null
      ..onWants = null
      ..removeListener(_changed);
    _mouseHeld.dispose();
  }
}
