import 'package:flutter/foundation.dart';
import 'package:otter_android_apps/services/android_link.dart';

/// What an app's window shows.
enum AppWindowState { starting, open, failed, helperGone }

/// One Android app in an Otter window, on a display the size of the
/// window.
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
    if (size == _size || size.$1 <= 0 || size.$2 <= 0) return;
    _size = size;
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
    if (opened != null && _size != size) _send(opened.display, _size!);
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
