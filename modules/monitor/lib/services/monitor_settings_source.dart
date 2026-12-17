import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/monitor_link.dart';
import 'package:otter_monitor/services/monitor_preferences.dart';

/// Where the Monitor page in Settings reads the monitor settings and saves
/// changes. The phone's desktop uses its monitor view model; the monitor's
/// desktop uses [RemoteMonitorSettings].
abstract interface class MonitorSettingsSource implements Listenable {
  MonitorSettings get settings;

  Future<void> updateSettings(MonitorSettings settings);
}

/// The monitor settings as the monitor's desktop sees them: saved in the
/// same preferences as the phone's, which it tells of each change, and read
/// again when the phone saves.
class RemoteMonitorSettings extends ChangeNotifier
    implements MonitorSettingsSource {
  RemoteMonitorSettings(this._preferences, this._link) {
    _subscription = _link.messages.listen((message) {
      if (message is MonitorSettingsChanged) unawaited(reload());
    });
    unawaited(reload());
  }

  final MonitorPreferences _preferences;
  final MonitorLink _link;
  late final StreamSubscription<MonitorMessage> _subscription;
  MonitorSettings _settings = const MonitorSettings();
  bool _disposed = false;

  @override
  MonitorSettings get settings => _settings;

  Future<void> reload() async {
    final settings = MonitorSettings.decode(await _preferences.read());
    if (_disposed || settings == _settings) return;
    _settings = settings;
    notifyListeners();
  }

  @override
  Future<void> updateSettings(MonitorSettings settings) async {
    if (settings == _settings) return;
    _settings = settings;
    notifyListeners();
    await _preferences.write(settings.encode());
    if (!_disposed) _link.send(const MonitorSettingsChanged());
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
