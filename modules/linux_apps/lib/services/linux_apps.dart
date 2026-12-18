import 'dart:async';

import 'package:fluffy_desktop_core/fluffy_desktop_core.dart';
import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/scheduler.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/ui/linux_window_view.dart';

/// Each Linux program's window as an Otter window: an app that exists
/// while the program has the window open.
///
/// The desktop asks this provider for those apps beside its own. When a
/// program opens a window, an Otter window opens for it; when the program
/// closes it, the Otter window closes; closing the Otter window asks the
/// program to close.
class LinuxApps implements ApplicationProvider {
  LinuxApps(this.compositor) {
    compositor
      ..addListener(_sync)
      ..nextFrame = (callback) =>
          SchedulerBinding.instance.scheduleFrameCallback((_) => callback());
  }

  /// The windows programs have open.
  final LinuxCompositor compositor;

  DesktopController? _controller;
  final _apps = <LinuxWindow, ({Application app, WindowId? window})>{};
  int _next = 0;

  /// Windows the person asked to close, until their program answers: a
  /// second close quits the program.
  final _closing = <LinuxWindow, Timer>{};

  /// How long a program has to close before its window says it hasn't.
  static const patience = Duration(seconds: 2);

  /// Opens and closes Otter windows through [controller] from now on.
  void attach(DesktopController controller) {
    _controller = controller;
    _sync();
  }

  @override
  Iterable<Application> get applications => [
    for (final entry in _apps.values) entry.app,
  ];

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    final linux = _apps.entries
        .firstWhere((entry) => entry.value.app.id == app)
        .key;
    return WindowSurface(
      LinuxWindowView(window: linux),
      onSize: (size, ratio) {
        // Programs draw for the screen's pixels, so their text is sharp.
        compositor.pixelRatio = ratio;
        linux.resize(size.width.floor(), size.height.floor());
      },
      // The program decides: it may ask about unsaved work, or refuse.
      // Its window closes when it closes its toplevel. Asked again, Otter
      // quits it.
      onCloseRequest: () {
        if (_closing.containsKey(linux)) {
          linux.forceQuit();
        } else {
          linux.close();
          _closing[linux] = Timer(patience, () {
            if (!linux.closed) linux.stuck = true;
          });
        }
        return linux.closed;
      },
      onDispose: linux.close,
    );
  }

  void _sync() {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    final open = compositor.windows.toSet();
    for (final gone in _apps.keys.where((w) => !open.contains(w)).toList()) {
      _closing.remove(gone)?.cancel();
      final entry = _apps.remove(gone)!;
      if (entry.window case final id?) {
        controller.close(id);
      }
    }
    for (final window in open.where((w) => !_apps.containsKey(w))) {
      // A program that opens a window, such as one asking about unsaved
      // work, is answering: closing again asks again.
      for (final asked in _closing.keys.toList()) {
        if (asked.client == window.client) {
          _closing.remove(asked)!.cancel();
          asked.stuck = false;
        }
      }
      final app = Application(
        AppId('linux-${_next++}'),
        'Linux',
        titleOf: () => switch ((window.title, window.appId)) {
          (final title, _) when title.isNotEmpty => title,
          (_, final id) when id.isNotEmpty => id,
          _ => 'Linux',
        },
      );
      _apps[window] = (app: app, window: null);
      _apps[window] = (app: app, window: controller.open(app.id));
    }
  }

  /// Stops following the compositor.
  void dispose() {
    compositor.removeListener(_sync);
    for (final timer in _closing.values) {
      timer.cancel();
    }
    _closing.clear();
  }
}
