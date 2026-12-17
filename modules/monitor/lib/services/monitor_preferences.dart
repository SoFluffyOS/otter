/// Where the monitor settings live. The app hands one over, so this module
/// needs no storage plugin of its own.
abstract interface class MonitorPreferences {
  Future<String?> read();

  Future<void> write(String snapshot);
}

/// [MonitorPreferences] that last as long as the app, for tests and for
/// platforms that keep nothing.
class MemoryMonitorPreferences implements MonitorPreferences {
  MemoryMonitorPreferences([this.snapshot]);

  String? snapshot;

  @override
  Future<String?> read() async => snapshot;

  @override
  Future<void> write(String snapshot) async => this.snapshot = snapshot;
}
