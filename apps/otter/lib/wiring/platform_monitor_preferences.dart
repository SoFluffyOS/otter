import 'package:otter_monitor/otter_monitor.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Monitor settings in the app's preferences, beside the desktop's.
class PlatformMonitorPreferences implements MonitorPreferences {
  static const key = 'monitor.settings';
  late final _plugin = SharedPreferencesAsync();

  @override
  Future<String?> read() => _plugin.getString(key);

  @override
  Future<void> write(String snapshot) => _plugin.setString(key, snapshot);
}
