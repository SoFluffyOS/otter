/// Keeps what Otter knows about its updates, as one string.
abstract interface class UpdatePreferences {
  Future<String?> read();
  Future<void> write(String snapshot);
}

class MemoryUpdatePreferences implements UpdatePreferences {
  MemoryUpdatePreferences([this.snapshot]);

  String? snapshot;

  @override
  Future<String?> read() async => snapshot;

  @override
  Future<void> write(String snapshot) async => this.snapshot = snapshot;
}
