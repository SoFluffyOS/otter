import 'dart:ui' as ui;

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:path/path.dart' as p;

/// Keeps pictures of the desktop among the phone's own screenshots. At a
/// monitor, the phone's buttons only take one of the touchpad.
class Screenshots {
  const Screenshots._();

  static const _channel = MethodChannel('dev.sofluffy.otter/screenshots');

  static const id = NotificationId('screenshot');

  /// Null where the system has keys of its own for this, and before
  /// Android 10.
  static Future<Screenshots?> forPlatform() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _channel.invokeMethod<bool>('supported') ?? false
          ? const Screenshots._()
          : null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Writes [image] and tells [desktop] where it is, or that it failed.
  /// [source] shows the phone's files.
  Future<void> keep(
    ui.Image image,
    DesktopViewModel desktop, {
    required SourceId source,
  }) async {
    final ByteData? png;
    try {
      png = await image.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      image.dispose();
    }
    final path = png == null ? null : await _write(Uint8List.sublistView(png));
    final l10n = otterDesktopL10n();
    desktop.tellOfFile(
      id,
      title: path == null ? l10n.screenshotFailed : l10n.screenshotSaved,
      body: path == null ? l10n.screenshotFailedBody : l10n.screenshotSavedBody,
      source: source,
      folder: path == null ? null : ResourceId(p.dirname(path)),
      item: path == null ? null : ResourceId(path),
    );
  }

  Future<String?> _write(Uint8List png) async {
    try {
      return await _channel.invokeMethod<String>('keep', {
        'name': fileName(DateTime.now()),
        'png': png,
      });
    } on PlatformException {
      return null;
    }
  }

  /// Named as Android names its own, so that they sort together.
  @visibleForTesting
  static String fileName(DateTime now) {
    final text = now.toIso8601String();
    final day = text.substring(0, 10).replaceAll('-', '');
    final time = text.substring(11, 19).replaceAll(':', '');
    return 'Screenshot_$day-$time.png';
  }
}
