import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// The device's clipboard, which on Android also says when it last changed.
class PlatformClipboard extends DeviceClipboard {
  const PlatformClipboard();

  static const _channel = MethodChannel('dev.sofluffy.otter/clipboard');

  @override
  Future<Object?> stamp() async =>
      defaultTargetPlatform == TargetPlatform.android
      ? _channel.invokeMethod<int>('stamp')
      : null;
}
