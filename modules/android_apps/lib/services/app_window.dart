import 'package:flutter/foundation.dart';
import 'package:otter_android_apps/services/android_link.dart';

/// What an app's window shows.
enum AppWindowState { starting, open, failed, helperGone }

/// One Android app in an Otter window, on a display the size of the
/// window.
///
/// An app that wants the other shape, as a video in full screen or an app
/// made for a phone held upright, gets it: the window turns, and back when
/// the app is done. A window that can't, or that the person gave its shape
/// since, stays, and Android leaves bands beside the app.
class AppWindow extends ChangeNotifier {
  AppWindow(this.link, this.app);

  final AndroidLink link;
  final PhoneApp app;

  AppWindowState get state => _state;
  AppWindowState _state = AppWindowState.starting;

  /// The app's display and picture, while it's open.
  AppPicture? get picture => _picture;
  AppPicture? _picture;

  /// Told when the app moved to the phone's screen.
  VoidCallback? onLeft;

  /// Asked to give the window's content its height for its width. False when
  /// it can't.
  bool Function()? onTurn;

  /// Whether the window has its other shape for the app.
  bool _turned = false;

  /// Whether the next size is that of the window turning.
  bool _turning = false;

  /// How many pixels a point has.
  double ratio = 1;

  (int, int, int)? _size;
  bool _asked = false, _disposed = false;

  /// Android's density for [ratio]: 160 dots an inch are one to the point.
  static int densityFor(double ratio) => (ratio * 160).round();

  /// The window's size. The first one starts the app.
  Future<void> resize(double width, double height, double pixels) async {
    ratio = pixels;
    final size = (
      (width * pixels).round(),
      (height * pixels).round(),
      densityFor(pixels),
    );
    final before = _size;
    if (size == before || size.$1 <= 0 || size.$2 <= 0) return;
    _size = size;
    // The person gave it this shape.
    if (before != null && !_turning && _wide(size) != _wide(before)) {
      _turned = false;
    }
    _turning = false;
    if (_picture case final picture?) {
      _send(picture.display, size);
      return;
    }
    if (_asked) return;
    _asked = true;
    final opened = await link.open(
      app.id,
      width: size.$1,
      height: size.$2,
      density: size.$3,
    );
    if (_disposed) {
      // Closed while it started.
      if (opened != null) link.close(opened.display);
      return;
    }
    _picture = opened;
    _show(
      opened == null
          ? (link.connected ? AppWindowState.failed : AppWindowState.helperGone)
          : AppWindowState.open,
    );
    if (opened == null) return;
    if (_size != size) _send(opened.display, _size!);
    wants(link.shapeOf(opened.display));
  }

  static bool _wide((int, int, int) size) => size.$1 > size.$2;

  /// The app wants [shape].
  void wants(AppShape shape) {
    final size = _size;
    if (_picture == null || size == null) return;
    final turn = switch (shape) {
      AppShape.any => _turned,
      AppShape.wide => !_wide(size),
      AppShape.tall => _wide(size),
    };
    if (!turn || !(onTurn?.call() ?? false)) return;
    _turning = true;
    _turned = !_turned;
  }

  void _send(int display, (int, int, int) size) =>
      link.resize(display, width: size.$1, height: size.$2, density: size.$3);

  /// The helper ended, and every app with it.
  void helperEnded() {
    if (_state != AppWindowState.open) return;
    _picture = null;
    _show(AppWindowState.helperGone);
  }

  void back() {
    if (_picture case final picture?) link.back(picture.display);
  }

  /// Puts the app on the phone's own screen. It has no picture here any
  /// more, so its window closes.
  void toPhone() {
    final picture = _picture;
    if (picture == null) return;
    _picture = null;
    link.toPhone(picture.display);
    onLeft?.call();
  }

  void _show(AppWindowState state) {
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_picture case final picture?) link.close(picture.display);
    super.dispose();
  }
}
