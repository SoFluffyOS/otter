part of 'compositor.dart';

/// Programs that keep the screen on, as a player does during a video.
class _IdleInhibitManagerHandler extends ZwpIdleInhibitManagerV1Handler {
  _IdleInhibitManagerHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void createInhibitor(
    ZwpIdleInhibitManagerV1 resource,
    ZwpIdleInhibitorV1 id,
    WlSurface surface,
  ) {
    final handler = surface.handler;
    if (handler is! _SurfaceHandler) return;
    compositor._inhibitors[id] = handler.surface;
    id
      ..handler = _IdleInhibitorHandler()
      ..onDestroy(() {
        compositor._inhibitors.remove(id);
        compositor._checkAwake();
      });
    compositor._checkAwake();
  }
}

class _IdleInhibitorHandler extends ZwpIdleInhibitorV1Handler {}
