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

  /// The monitor Otter showed on was unplugged.
  unplugged,
}

/// The phone's side of a monitor: which are attached, whether Otter shows
/// on one, and whether the phone is its touchpad or back to its own
/// desktop.
class MonitorViewModel extends ChangeNotifier implements MonitorSettingsSource {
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
  String? _problemName;
  bool _touchpad = true;
  bool _typing = false;
  bool _started = false;
  bool _disposed = false;

  /// Monitors whose desktop this person closed: they stay closed until
  /// plugged in again, even with automatic opening on.
  final _dismissed = <int>{};

  /// Monitors that keep to mirroring whose notice this person put away.
  final _hushed = <int>{};

  List<MonitorDisplay> get displays => _displays;

  /// The monitor Otter shows on, or null.
  MonitorDisplay? get open {
    for (final display in _displays) {
      if (display.id == _openOn) return display;
    }
    return null;
  }

  bool get showing => _openOn != null;

  @override
  MonitorSettings get settings => _settings;

  MonitorProblem? get problem => _problem;

  /// The name of the monitor the problem is about.
  String get problemName => _problemName ?? 'The monitor';

  /// An attached monitor the system keeps to mirroring the phone, while
  /// none could show Otter: worth one notice, so the person knows why.
  MonitorDisplay? get mirroring {
    if (showing || offer != null) return null;
    for (final display in _displays) {
      if (!display.canOpen && !_hushed.contains(display.id)) return display;
    }
    return null;
  }

  /// Puts the mirroring notice away until that monitor is plugged in again.
  void hushMirroring() {
    if (mirroring case final display?) _hushed.add(display.id);
    _sync();
  }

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
    _problemName = display.name;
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
    _problemName = null;
    _sync();
  }

  @override
  Future<void> updateSettings(MonitorSettings settings) async {
    if (settings == _settings) return;
    _settings = settings;
    _sync();
    await _preferences.write(settings.encode());
    if (showing) link.send(const MonitorSettingsChanged());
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
    _hushed.retainWhere(attached.contains);
    if (_openOn case final id? when !attached.contains(id)) _unplugged(id);
    _displays = displays;
    _sync();
    unawaited(_autoOpen());
  }

  void _sessionChanged(int? id) {
    final was = _openOn;
    _openOn = id;
    if (id == null) {
      _typing = false;
      // The session can end before the system tells of the unplugging.
      if (was != null) unawaited(_endedOn(was));
    }
    _sync();
  }

  Future<void> _endedOn(int id) async {
    final displays = await service.displays();
    if (_disposed || displays.any((d) => d.id == id)) return;
    _unplugged(id);
    _sync();
  }

  void _unplugged(int id) {
    if (_problem == MonitorProblem.unplugged) return;
    for (final display in _displays) {
      if (display.id == id) _problemName = display.name;
    }
    _problem = MonitorProblem.unplugged;
    _openOn = null;
    _typing = false;
  }

  void _received(MonitorMessage message) {
    switch (message) {
      case MonitorState(:final typing):
        _typing = typing;
        _sync();
      case MonitorSettingsChanged():
        unawaited(_reloadSettings());
      default:
    }
  }

  /// The monitor's Settings saved new monitor settings.
  Future<void> _reloadSettings() async {
    final settings = MonitorSettings.decode(await _preferences.read());
    if (_disposed || settings == _settings) return;
    _settings = settings;
    _sync();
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
