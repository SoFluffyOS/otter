import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Hears of what opens on the phone's own screen while the desktop is on a
/// monitor: a permission's page, another app, the photo picker. Otter's
/// pointer only reaches Otter, so Android's pages never open on the monitor.
class PhonePages {
  PhonePages({required VoidCallback onOpened, required VoidCallback onBack}) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'opened':
          onOpened();
        case 'back':
          onBack();
      }
    });
  }

  static const _channel = MethodChannel('dev.sofluffy.otter/phone');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void dispose() => _channel.setMethodCallHandler(null);
}
