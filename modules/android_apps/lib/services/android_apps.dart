import 'dart:async';

import 'package:fluffy_desktop_core/fluffy_desktop_core.dart';
import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_android_apps/services/android_link.dart';
import 'package:otter_android_apps/services/app_window.dart';
import 'package:otter_android_apps/ui/android_window_view.dart';

/// The phone's apps as Otter apps. While the helper runs, each opens in an
/// Otter window with Otter's title bar. Without it they open on the phone's
/// own screen.
class AndroidApps implements ApplicationProvider {
  AndroidApps(this.link) {
    link
      ..onEnded = _ended
      ..addListener(_changed);
  }

  final AndroidLink link;

  DesktopController? _controller;
  final _open = <AppWindow, WindowId>{};
  Map<AppId, ({Application app, PhoneApp phone})>? _listed;
  final _icons = <String, Future<Uint8List?>>{};

  static const _prefix = 'android:';

  /// Whether [app] is one of these.
  static bool owns(AppId app) => app.value.startsWith(_prefix);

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
    final shown = AppWindow(link, listed.phone)
      ..onLeft = () => _controller?.close(window);
    _open[shown] = window;
    return WindowSurface(
      AndroidWindowView(window: shown),
      onSize: (size, ratio) =>
          unawaited(shown.resize(size.width, size.height, ratio)),
      onDispose: () {
        _open.remove(shown);
        shown.dispose();
      },
    );
  }

  /// The app closed by itself, so its window goes too.
  void _ended(int display) {
    for (final MapEntry(key: shown, value: window) in _open.entries.toList()) {
      if (shown.picture?.display == display) _controller?.close(window);
    }
  }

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
      ..removeListener(_changed);
  }
}
