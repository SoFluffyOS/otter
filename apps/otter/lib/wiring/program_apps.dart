import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_android_apps/otter_android_apps.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

/// Linux and Windows programs and the phone's apps as one source of apps.
class ProgramApps implements ApplicationProvider {
  const ProgramApps({this.linux, this.windows, this.android});

  final LinuxApps? linux;
  final WindowsApps? windows;
  final AndroidApps? android;

  @override
  Iterable<Application> get applications => [
    ...?linux?.applications,
    ...?windows?.applications,
    ...?android?.applications,
  ];

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) {
    final source = WindowsApps.owns(app)
        ? windows
        : AndroidApps.owns(app)
        ? android
        : linux;
    if (source == null) throw UnsupportedError('No program for $app');
    return source.launch(app, window);
  }

  /// Opens and closes Otter windows through [controller] from now on.
  void attach(DesktopController controller) {
    linux?.attach(controller);
    windows?.attach(controller);
    android?.attach(controller);
  }

  /// The picture of the program behind [app], [size] across, or null when
  /// it isn't one of these or has none.
  Widget? icon(AppId app, double size) {
    if (windows case final windows? when WindowsApps.owns(app)) {
      return WindowsAppIcon(windows, app, size: size);
    }
    if (android case final android? when AndroidApps.owns(app)) {
      return AndroidAppIcon(android, app, size: size);
    }
    return switch (linux?.iconOf(app)) {
      final path? => ProgramIcon(path, size: size),
      null => null,
    };
  }
}
