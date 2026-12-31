import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// Plays Debian's sound through Android. Elsewhere Debian stays silent.
class PlatformSound implements SoundOutput {
  static const _channel = MethodChannel('dev.sofluffy.otter/sound');

  static SoundOutput? forPlatform() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? PlatformSound()
      : null;

  @override
  Future<void> open(String path) => _channel.invokeMethod<void>('open', {
    'path': path,
    'rate': SoundHost.rate,
  });

  @override
  Future<void> close() => _channel.invokeMethod<void>('close');
}
