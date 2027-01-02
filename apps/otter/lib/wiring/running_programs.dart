import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/otter_desktop.dart';

/// Keeps commands in the Terminal and programs going while the person is in
/// another app. Android freezes an app about a minute after it's left, with
/// everything that runs in it, unless it shows a notification. So while
/// something runs there is one, until the person is back or it ends.
class RunningPrograms {
  /// [running] says whether anything does, at the time.
  RunningPrograms(this._running) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'left':
          _left();
        case 'back':
          _checks?.cancel();
          _checks = null;
      }
    });
  }

  static const _channel = MethodChannel('dev.sofluffy.otter/running');

  /// How often it looks whether everything has ended while the person is away.
  static const pace = Duration(seconds: 30);

  /// Whether this device needs it.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final bool Function() _running;
  Timer? _checks;

  void _left() {
    if (_checks != null) return;
    // One may still show, from when the person left before.
    if (!_running()) return _tell('end');
    final l10n = otterDesktopL10n();
    _tell('keep', {
      'channel': l10n.runningChannel,
      'title': l10n.runningTitle,
      'body': l10n.runningBody,
      'stayAwake': l10n.runningStayAwake,
      'awakeBody': l10n.runningAwakeBody,
      'sleep': l10n.runningSleep,
    });
    _checks = Timer.periodic(pace, (timer) {
      if (_running()) return;
      timer.cancel();
      _checks = null;
      _tell('end');
    });
  }

  void _tell(String what, [Map<String, String>? words]) => unawaited(
    _channel
        .invokeMethod<void>(what, words)
        .onError<MissingPluginException>((_, _) {}),
  );

  void dispose() {
    _channel.setMethodCallHandler(null);
    if (_checks == null) return;
    _checks!.cancel();
    _checks = null;
    _tell('end');
  }
}
