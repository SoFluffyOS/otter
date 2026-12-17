import 'package:fluffy_desktop/fluffy_desktop.dart';

/// Implemented by the app runner. Returns `null` where the device has no
/// battery or the platform does not report one.
abstract interface class BatteryBackend {
  Future<BatteryStatus?> read();
}
