import 'package:flutter/foundation.dart';
import 'package:otter_monitor/models/models.dart';

/// Where the Monitor page in Settings reads the monitor settings and saves
/// changes.
abstract interface class MonitorSettingsSource implements Listenable {
  MonitorSettings get settings;

  Future<void> updateSettings(MonitorSettings settings);
}
