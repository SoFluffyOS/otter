import 'package:otter_runtime/otter_runtime.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which runtime the Terminal uses, in the app's preferences.
class PlatformRuntimePreferences implements RuntimePreferences {
  static const key = 'runtime.settings';
  late final _plugin = SharedPreferencesAsync();

  @override
  Future<String?> read() => _plugin.getString(key);

  @override
  Future<void> write(String snapshot) => _plugin.setString(key, snapshot);
}
