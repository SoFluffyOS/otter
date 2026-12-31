import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/otter_desktop.dart';

/// Tells Otter's backup agent on Android what it may copy. Other platforms
/// have no backup of their own.
class PlatformBackup implements BackupBackend {
  static const _channel = MethodChannel('dev.sofluffy.otter/backup');

  static BackupBackend? forPlatform() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? PlatformBackup()
      : null;

  @override
  Future<bool> read() async =>
      await _channel.invokeMethod<bool>('read') ?? false;

  @override
  Future<void> write({required bool on}) async {
    final kept = await _channel.invokeMethod<bool>('write', {'on': on});
    if (kept != true) throw PlatformException(code: 'unkept');
  }
}
