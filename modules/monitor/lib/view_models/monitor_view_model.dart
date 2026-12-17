import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:otter_display/otter_display.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

/// Why the second desktop did not open.
enum MonitorProblem {
  /// The system does not let Otter show a window on that monitor.
  notAllowed,

  /// The monitor went away before it opened.
  gone,
}

/// The phone's side of a monitor: which are attached, whether Otter shows
/// on one, and whether the phone is its touchpad or back to its own
/// desktop.
class MonitorViewModel extends ChangeNotifier {
  MonitorViewModel(this.service, this._preferences)
    : link = MonitorLink(service);

  final DisplayService service;
  final MonitorPreferences _preferences;

  /// The line to the monitor's engine.
  final MonitorLink link;

  final _subscriptions = <StreamSubscription<Object?>>[];
  List<MonitorDisplay> _displays = const [];
  int? _openOn;
  MonitorSettings _settings = const MonitorSettings();
  MonitorProblem? _problem;
  bool _touchpad = true;
  bool _typing = false;
  bool _started = false;
  bool _disposed = false;

  /// Monitors whose desktop this person closed: they stay closed until
  /// plugged in again, even with automatic opening on.
  final _dismissed = <int>{};

  List<MonitorDisplay> get displays => _displays;

  /// The monitor Otter shows on, or null.
  MonitorDisplay? get open {
    for (final display in _displays) {
      if (display.id == _openOn) return display;
    }
    return null;
  }

  bool get showing => _openOn != null;

  MonitorSettings get settings => _settings;

  MonitorProblem? get problem => _problem;

  /// Whether the phone shows the touchpad rather than its own desktop.
  bool get touchpad => showing && _touchpad;

  /// Whether a text field on the monitor waits for typing.
  bool get typing => showing && _typing;

  /// A monitor that could show Otter but doesn't, to offer.
  MonitorDisplay? get offer {
    if (showing) return null;
    for (final display in _displays) {
      if (display.canOpen) return display;
    }
    return null;
  }

  Future<void> start() async {
    if (_started || !service.isSupported) return;
    _started = true;
    if (await service.role() != EngineRole.phone) return;
    _settings = MonitorSettings.decode(await _preferences.read());
    _subscriptions
      ..add(service.displayChanges.listen(_displaysChanged))
      ..add(service.sessionChanges.listen(_sessionChanged))
      ..add(link.messages.listen(_received));
    _displays = await service.displays();
    _openOn = await service.openDisplay();
    if (_disposed) return;
    _sync();
    await _autoOpen();
  }

  /// Otter came back to the front: the system may allow opening now.
  Future<void> resumed() => _autoOpen();

  Future<void> _autoOpen() async {
    if (!_settings.autoOpen || showing) return;
    for (final display in _displays) {
      if (display.canOpen && !_dismissed.contains(display.id)) {
        await openOn(display);
        return;
      }
    }
  }

  Future<void> openOn(MonitorDisplay display) async {
    _problem = null;
    final outcome = await service.open(display.id);
    switch (outcome) {
      case OpenOutcome.opened || OpenOutcome.alreadyOpen:
        _dismissed.remove(display.id);
        _openOn = display.id;
        _touchpad = true;
      case OpenOutcome.notAllowed:
        _problem = MonitorProblem.notAllowed;
      case OpenOutcome.gone:
        _problem = MonitorProblem.gone;
    }
    _sync();
  }

  /// Closes the monitor's desktop. It stays closed until the monitor is
  /// plugged in again or opened by hand.
  Future<void> close() async {
    if (_openOn case final id?) _dismissed.add(id);
    await service.close();
  }

  void useTouchpad() {
    _touchpad = true;
    _sync();
  }

  void usePhone() {
    _touchpad = false;
    _sync();
  }

  void dismissProblem() {
    _problem = null;
    _sync();
  }

  Future<void> updateSettings(MonitorSettings settings) async {
    if (settings == _settings) return;
    _settings = settings;
    _sync();
    await _preferences.write(settings.encode());
  }

  /// Asks the monitor's desktop to run a desktop command, such as
  /// `launcher` or `cycle`.
  void runCommand(String id) => link.send(CommandRequested(id));

  /// Tells the monitor's desktop the shared preferences changed.
  void preferencesChanged() {
    if (showing) link.send(const PreferencesChanged());
  }

  void _displaysChanged(List<MonitorDisplay> displays) {
    final attached = {for (final d in displays) d.id};
    // Unplugged, a monitor's choice is forgotten.
    _dismissed.retainWhere(attached.contains);
    _displays = displays;
    _sync();
    unawaited(_autoOpen());
  }

  void _sessionChanged(int? id) {
    _openOn = id;
    if (id == null) _typing = false;
    _sync();
  }

  void _received(MonitorMessage message) {
    if (message case MonitorState(:final typing)) {
      _typing = typing;
      _sync();
    }
  }

  void _sync() {
    if (_disposed) return;
    unawaited(service.keepScreenOn(touchpad));
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    link.dispose();
    super.dispose();
  }
}
