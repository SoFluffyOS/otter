import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

const _channel = MethodChannel('dev.sofluffy.otter/clipboard');

/// The device's clipboard, which on Android also holds pictures and says
/// when it last changed.
class PlatformClipboard extends DeviceClipboard {
  const PlatformClipboard();

  @override
  bool get hasPictures => defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> writeText(String text, {bool secret = false}) =>
      secret && hasPictures
      ? _channel.invokeMethod<void>('writeSecret', {'text': text})
      : super.writeText(text);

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

/// The texts copied in Otter and in the programs it runs, as they are copied.
/// What another app copied joins them only when the person opens the history:
/// Android tells them each time Otter reads that. Passwords an app marked as
/// such are left out.
class PlatformClipboardHistory extends ClipboardHistory {
  PlatformClipboardHistory() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await _take(any: false);
    });
  }

  /// Null where nothing tells when something is copied.
  static PlatformClipboardHistory? forPlatform() =>
      !kIsWeb && Platform.isAndroid ? PlatformClipboardHistory() : null;

  /// When the text last taken was copied, so one cleared stays away.
  int? _last;

  @override
  Future<void> look() => _take(any: true);

  Future<void> _take({required bool any}) async {
    final copied = await _channel.invokeMapMethod<String, Object?>('copied', {
      'any': any,
    });
    if (copied case {'stamp': final int stamp, 'text': final String text}
        when stamp != _last) {
      _last = stamp;
      add(text);
    }
  }

  void dispose() => _channel.setMethodCallHandler(null);
}
