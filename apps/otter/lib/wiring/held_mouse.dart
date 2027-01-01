import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:otter_monitor/otter_monitor.dart';

/// A mouse plugged into the device while a game holds it: Android tells how
/// far it moves then, and no edge of the screen stops it. Its movements and
/// buttons go on from where the pointer last was, in the game.
///
/// The buttons at the side of a mouse, for back and forward, come from here
/// at any time.
class HeldMouse {
  HeldMouse(this._held, {RemotePointer? pointer})
    : _pointer = pointer ?? RemotePointer(device: 7301) {
    _pointer.held = true;
    _channel.setMethodCallHandler(_take);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_follow);
    _held.addListener(_changed);
    _changed();
  }

  static const _channel = MethodChannel('dev.sofluffy.otter/mouse');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final ValueListenable<bool> _held;
  final RemotePointer _pointer;

  /// How far a notch of the wheel scrolls, in points, as with Flutter's own
  /// mouse on Android.
  static const _notch = 48.0;

  /// Whether another button is down, as during a drag.
  bool _others = false;

  void _follow(PointerEvent event) {
    if (_held.value || event.device == _pointer.device) return;
    _pointer.place(event.position);
    _others = event.down && event.buttons != 0;
  }

  void _changed() {
    _others = false;
    if (!_held.value) _pointer.leave();
    _tell();
  }

  void _tell() {
    unawaited(
      _channel
          .invokeMethod<void>('hold', _held.value)
          .onError<MissingPluginException>((_, _) {}),
    );
  }

  Future<void> _take(MethodCall call) async {
    // The desktop shows on another screen now, which doesn't know yet.
    if (call.method == 'attached') return _tell();
    if (call.method == 'side') return _side(call.arguments);
    if (!_held.value) return;
    switch ((call.method, call.arguments)) {
      case ('moved', [final double x, final double y, final int buttons]):
        _pointer.moveBy(x, y);
        for (final (button, flag) in const [
          (PointerButton.primary, kPrimaryMouseButton),
          (PointerButton.secondary, kSecondaryMouseButton),
          (PointerButton.middle, kMiddleMouseButton),
        ]) {
          if (buttons & flag != 0) {
            _pointer.press(button);
          } else {
            _pointer.release(button);
          }
        }
      case ('scrolled', [final double x, final double y]):
        _pointer.scroll(-x * _notch, -y * _notch);
    }
  }

  void _side(Object? told) {
    if (_pointer.position == null) return;
    if (told case [final int flag, final bool pressed]) {
      final button = flag == kBackMouseButton
          ? PointerButton.back
          : PointerButton.forward;
      if (pressed) {
        if (!_others) _pointer.press(button);
      } else {
        _pointer.release(button);
        if (!_held.value) _pointer.leave();
      }
    }
  }

  void dispose() {
    _held.removeListener(_changed);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_follow);
    _channel.setMethodCallHandler(null);
    _pointer.dispose();
  }
}
