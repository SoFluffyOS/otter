import 'package:flutter/foundation.dart';

/// Implemented by the app runner, where the system copies apps' data away.
abstract interface class BackupBackend {
  Future<bool> read();

  /// Throws when the choice couldn't be kept.
  Future<void> write({required bool on});
}

/// Whether the system's own backup may take notes and settings along. Off
/// until the person turns it on.
class BackupChoice extends ChangeNotifier {
  BackupChoice(this._backend);

  final BackupBackend _backend;
  bool _on = false;
  bool _disposed = false;

  bool get on => _on;

  Future<void> load() => _settle(_backend.read);

  /// Shows [on] only once the system will act on it.
  Future<void> turn({required bool on}) => _settle(() async {
    await _backend.write(on: on);
    return on;
  });

  Future<void> _settle(Future<bool> Function() choose) async {
    final bool now;
    try {
      now = await choose();
    } on Exception catch (error) {
      debugPrint('backup: ${error.runtimeType}');
      return;
    }
    if (_disposed || now == _on) return;
    _on = now;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
