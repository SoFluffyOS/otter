/// Implemented by the app runner. Reads are restricted to this module's keys.
abstract interface class PreferencesBackend {
  Future<Map<String, Object?>> read(Set<String> keys);
  Future<void> write(String key, String value);
}
