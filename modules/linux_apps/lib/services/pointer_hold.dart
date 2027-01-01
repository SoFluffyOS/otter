part of 'compositor.dart';

/// Games that turn the view with the mouse: they lock the pointer where it
/// is, and hear how far the mouse moves instead. Xwayland asks for the same
/// on behalf of X programs.
class _PointerHolds {
  _PointerHolds(this._seat);
  final _Seat _seat;

  final _relative = <Client, List<ZwpRelativePointerV1>>{};

  /// What programs asked for, by the surface it's for: one each.
  final _holds = <LinuxSurface, _PointerHold>{};

  /// Whether the mouse only tells how far it moves now.
  final held = ValueNotifier(false);

  void addRelative(ZwpRelativePointerV1 pointer) {
    final list = _relative.putIfAbsent(pointer.client, () => []);
    list.add(pointer);
    pointer
      ..handler = _RelativePointerHandler()
      ..onDestroy(() => list.remove(pointer));
  }

  /// Takes [hold] for [surface], or false when it has one already.
  bool add(LinuxSurface surface, _PointerHold hold) {
    if (_holds.containsKey(surface)) return false;
    _holds[surface] = hold;
    hold.resource.onDestroy(() {
      if (_holds[surface] == hold) _holds.remove(surface);
      check();
    });
    check();
    return true;
  }

  /// [surface] is gone: what was asked for it does nothing any more.
  void forget(LinuxSurface surface) {
    _holds.remove(surface);
    check();
  }

  /// A hold counts while the pointer is on its surface and the person in its
  /// window. One meant for a single time is over after that.
  void check() {
    var locked = false;
    for (final MapEntry(key: surface, value: hold) in _holds.entries) {
      final active =
          !hold.over &&
          _seat._pointed == surface &&
          _seat._present &&
          _seat._pointedWindow == _seat._focused;
      if (active != hold.active) {
        hold.active = active;
        if (!active && hold.once) hold.over = true;
        hold.tell();
      }
      locked |= active && hold.locks;
    }
    held.value = locked;
  }

  /// The mouse moved by ([dx], [dy]), in the pixels [surface] draws in.
  void moved(LinuxSurface surface, double dx, double dy) {
    if (dx == 0 && dy == 0) return;
    final list = _relative[surface._resource.client];
    if (list == null || list.isEmpty) return;
    final time = DateTime.now().microsecondsSinceEpoch;
    for (final pointer in list) {
      pointer.sendRelativeMotion(
        (time >> 32) & 0xffffffff,
        time & 0xffffffff,
        dx,
        dy,
        dx,
        dy,
      );
    }
  }
}

/// A program's wish for the pointer: to lock it where it is, or to keep it
/// inside the surface. Nothing keeps a mouse inside on Android, so that one
/// only ends when the pointer leaves, as the protocol allows.
class _PointerHold {
  _PointerHold(this.resource, int lifetime)
    : once = lifetime == ZwpPointerConstraintsV1Lifetime.oneshot;

  final Resource resource;

  /// Whether it ends for good when it stops counting.
  final bool once;
  bool active = false, over = false;

  bool get locks => resource is ZwpLockedPointerV1;

  void tell() {
    if (resource.destroyed) return;
    switch (resource) {
      case final ZwpLockedPointerV1 it:
        active ? it.sendLocked() : it.sendUnlocked();
      case final ZwpConfinedPointerV1 it:
        active ? it.sendConfined() : it.sendUnconfined();
    }
  }
}

class _PointerConstraintsHandler extends ZwpPointerConstraintsV1Handler {
  _PointerConstraintsHandler(this.holds);
  final _PointerHolds holds;

  void _add(ZwpPointerConstraintsV1 resource, WlSurface on, _PointerHold hold) {
    final handler = on.handler;
    if (handler is! _SurfaceHandler) return;
    if (holds.add(handler.surface, hold)) return;
    resource.postError(
      ZwpPointerConstraintsV1Error.alreadyConstrained,
      'the surface already has a pointer constraint',
    );
  }

  @override
  void lockPointer(
    ZwpPointerConstraintsV1 resource,
    ZwpLockedPointerV1 id,
    WlSurface surface,
    WlPointer pointer,
    WlRegion? region,
    int lifetime,
  ) {
    id.handler = _LockedPointerHandler();
    _add(resource, surface, _PointerHold(id, lifetime));
  }

  @override
  void confinePointer(
    ZwpPointerConstraintsV1 resource,
    ZwpConfinedPointerV1 id,
    WlSurface surface,
    WlPointer pointer,
    WlRegion? region,
    int lifetime,
  ) {
    id.handler = _ConfinedPointerHandler();
    _add(resource, surface, _PointerHold(id, lifetime));
  }
}

class _LockedPointerHandler extends ZwpLockedPointerV1Handler {}

class _ConfinedPointerHandler extends ZwpConfinedPointerV1Handler {}

class _RelativePointerManagerHandler
    extends ZwpRelativePointerManagerV1Handler {
  _RelativePointerManagerHandler(this.holds);
  final _PointerHolds holds;

  @override
  void getRelativePointer(
    ZwpRelativePointerManagerV1 resource,
    ZwpRelativePointerV1 id,
    WlPointer pointer,
  ) => holds.addRelative(id);
}

class _RelativePointerHandler extends ZwpRelativePointerV1Handler {}
