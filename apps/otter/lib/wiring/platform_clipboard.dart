import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// The device's clipboard, which on Android also holds pictures and says
/// when it last changed.
class PlatformClipboard extends DeviceClipboard {
  const PlatformClipboard();

  static const _channel = MethodChannel('dev.sofluffy.otter/clipboard');

  @override
  bool get hasPictures => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<Object?> stamp() async =>
      hasPictures ? _channel.invokeMethod<int>('stamp') : null;

  @override
  Future<List<String>> pictureTypes() async => hasPictures
      ? await _channel.invokeListMethod<String>('pictureTypes') ?? const []
      : const [];

  @override
  Future<Uint8List?> readPicture(String type) async => hasPictures
      ? _channel.invokeMethod<Uint8List>('readPicture', {'type': type})
      : null;

  @override
  Future<void> writePicture(Uint8List bytes, String type) async {
    if (!hasPictures) return;
    await _channel.invokeMethod<void>('writePicture', {
      'bytes': bytes,
      'type': type,
    });
  }
}
