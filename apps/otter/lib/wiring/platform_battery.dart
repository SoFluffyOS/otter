import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/otter_desktop.dart';

/// Reads the phone's battery from the Android activity. Other platforms
/// show no battery in the dock.
class PlatformBattery implements BatteryBackend {
  static const _channel = MethodChannel('dev.sofluffy.otter/battery');

  static BatteryBackend? forPlatform() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? PlatformBattery()
      : null;

  @override
  Future<BatteryStatus?> read() async {
    final data = await _channel.invokeMapMethod<String, Object?>('read');
    if (data == null) return null;
    final level = data['level'];
    final power = PowerSource.values
        .where((value) => value.name == data['power'])
        .firstOrNull;
    if (level is! int || power == null) return null;
    return (level: level.clamp(0, 100), power: power);
  }
}
