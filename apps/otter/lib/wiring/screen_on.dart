import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps the device's screen on while a program asks for it, as during a
/// video that nobody touches.
class ScreenOn {
  ScreenOn(this._wanted) {
    _channel.setMethodCallHandler((call) async {
      // The desktop shows on another screen now, which doesn't know yet.
      if (call.method == 'attached') _tell(_wanted.value);
    });
    _wanted.addListener(_changed);
    _changed();
  }

  static const _channel = MethodChannel('dev.sofluffy.otter/screen');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final ValueListenable<bool> _wanted;

  void _changed() => _tell(_wanted.value);

  void _tell(bool on) => unawaited(
    _channel
        .invokeMethod<void>('keepOn', on)
        .onError<MissingPluginException>((_, _) {}),
  );

  void dispose() {
    _wanted.removeListener(_changed);
    _channel.setMethodCallHandler(null);
    _tell(false);
  }
}
