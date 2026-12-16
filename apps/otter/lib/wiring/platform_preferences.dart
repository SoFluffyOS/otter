import 'package:otter_desktop/otter_desktop.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The platform adapter lives in the app. Neither desktop workspace needs
/// access to arbitrary host preferences.
class PlatformPreferences implements PreferencesBackend {
  late final _plugin = SharedPreferencesAsync();

  @override
  Future<Map<String, Object?>> read(Set<String> keys) =>
      _plugin.getAll(allowList: keys);

  @override
  Future<void> write(String key, String value) => _plugin.setString(key, value);
}
