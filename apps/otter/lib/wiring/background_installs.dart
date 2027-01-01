import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_install/otter_install.dart';

/// Keeps an install, or long work in Files, going while the person is in
/// another app or the screen is off. Android stops apps that do so unless they
/// show a notification, so it shows one, with the progress.
class BackgroundInstalls {
  /// Follows [sources], each something that takes long and what it says while
  /// it does. One with `ask` may ask to show notifications. Without that the
  /// work goes on too, only out of sight.
  BackgroundInstalls(this.sources) {
    for (final (source, _, ask: _) in sources) {
      source.addListener(_changed);
    }
  }

  static const _channel = MethodChannel('dev.sofluffy.otter/installs');

  /// Whether this device needs it.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final List<(Listenable, InstallNotice? Function(), {bool ask})> sources;

  /// What the notification shows, with the progress in percent.
  (String, int?)? _shown;

  void _changed() {
    final source = sources.where((source) => source.$2() != null).firstOrNull;
    final notice = source?.$2();
    final now = switch (notice) {
      null => null,
      (:final title, :final progress) => (
        title,
        progress == null ? null : (progress * 100).floor(),
      ),
    };
    if (now == _shown) return;
    _shown = now;
    unawaited(_tell(now, ask: source?.ask ?? false));
  }

  Future<void> _tell((String, int?)? notice, {bool ask = false}) async {
    try {
      await switch (notice) {
        null => _channel.invokeMethod<void>('hide'),
        (final title, final percent) => _channel.invokeMethod<void>('show', {
          'channel': otterDesktopL10n().installsChannel,
          'title': title,
          'percent': percent,
          'ask': ask,
        }),
      };
    } on PlatformException {
      // The install goes on for as long as Otter is open.
    } on MissingPluginException {
      // As above.
    }
  }

  void dispose() {
    for (final (source, _, ask: _) in sources) {
      source.removeListener(_changed);
    }
    if (_shown != null) unawaited(_tell(_shown = null));
  }
}
