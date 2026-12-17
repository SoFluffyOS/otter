import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_desktop/services/battery_backend.dart';

/// Polls [BatteryBackend] while the app runs. A failed read keeps the last
/// value for a short outage and hides the battery after repeated failures.
class DeviceStatus extends ChangeNotifier implements SystemStatus {
  DeviceStatus(this._backend, {this.interval = const Duration(minutes: 1)}) {
    unawaited(refresh());
    _timer = Timer.periodic(interval, (_) => unawaited(refresh()));
  }

  final BatteryBackend _backend;
  final Duration interval;
  Timer? _timer;
  BatteryStatus? _battery;
  int _failures = 0;
  bool _disposed = false;

  @override
  BatteryStatus? get battery => _battery;

  Future<void> refresh() async {
    BatteryStatus? next;
    try {
      next = await _backend.read();
      _failures = 0;
    } catch (_) {
      if (++_failures < 3) return;
    }
    if (_disposed || next == _battery) return;
    _battery = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
