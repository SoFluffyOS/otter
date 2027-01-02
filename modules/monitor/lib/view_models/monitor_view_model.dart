import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:otter_display/otter_display.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

/// Why the desktop isn't on the monitor.
enum MonitorProblem {
  /// The system does not let Otter show a window on that monitor.
  notAllowed,

  /// The monitor went away before it opened.
  gone,

  /// The monitor Otter showed on was unplugged.
  unplugged,
}

/// Where the desktop is and which monitors are attached.
///
/// Both engines have one. The desktop's takes the desktop to a monitor and
/// back, and knows whether it is there: [onMonitor]. The touchpad's only
/// runs while it is, and knows whether the phone shows the touchpad or a
/// desktop of its own: [touchpad].
class MonitorViewModel extends ChangeNotifier implements MonitorSettingsSource {
  MonitorViewModel(this.service, this._preferences)
    : link = MonitorLink(service);

  final DisplayService service;
  final MonitorPreferences _preferences;

  /// The line to the other engine.
  final MonitorLink link;

  final _subscriptions = <StreamSubscription<Object?>>[];
  List<MonitorDisplay> _displays = const [];
  EngineRole _role = EngineRole.desktop;
  int? _openOn;
  bool _arrived = false;
  MonitorSettings _settings = const MonitorSettings();
  MonitorProblem? _problem;
  String? _problemName;
  bool _touchpad = true;
  bool _typing = false;
  bool _openedOnPhone = false;
  bool _started = false;
  bool _disposed = false;

  /// Monitors whose desktop this person closed: they stay closed until
  /// plugged in again, even with automatic opening on.
  final _dismissed = <int>{};

  /// Monitors that keep to mirroring whose notice this person put away.
  final _hushed = <int>{};

  List<MonitorDisplay> get displays => _displays;

  /// The monitor Otter shows on, or is about to, or null.
  MonitorDisplay? get open {
    for (final display in _displays) {
      if (display.id == _openOn) return display;
    }
    return null;
  }

  String? _nameOf(int id) =>
      _displays.where((d) => d.id == id).firstOrNull?.name;

  bool get showing => _openOn != null;

  /// Whether this is the desktop, and it draws on a monitor now.
  bool get onMonitor => _role == EngineRole.desktop && _arrived;

  /// Whether something the person asked for on the monitor opened on the
  /// phone instead, and they aren't done with it yet.
  bool get openedOnPhone => onMonitor && _openedOnPhone;

  set openedOnPhone(bool opened) {
    if (opened == _openedOnPhone) return;
    _openedOnPhone = opened;
    _sync();
  }

  @override
  MonitorSettings get settings => _settings;

  MonitorProblem? get problem => _problem;

  /// The name of the monitor the problem is about, when known.
  String? get problemName => _problemName;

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

  /// Whether this is the phone's engine while the desktop is on a monitor.
  bool get beside => _role == EngineRole.touchpad && showing;

  /// Whether the phone shows the touchpad then, rather than a desktop.
  bool get touchpad => beside && _touchpad;

  /// Whether a text field on the monitor waits for typing.
  bool get typing => beside && _typing;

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
    _role = await service.role();
    if (_disposed) return;
    _settings = MonitorSettings.decode(await _preferences.read());
    _subscriptions
      ..add(service.displayChanges.listen(_displaysChanged))
      ..add(service.sessionChanges.listen(_sessionChanged))
      ..add(link.messages.listen(_received));
    _displays = await service.displays();
    _openOn = await service.openDisplay();
    _arrived = showing;
    if (_disposed) return;
    if (_role == EngineRole.touchpad) link.send(const StateRequested());
    _sync();
    await _autoOpen();
  }

  /// Otter came back to the front: the system may allow opening now.
  Future<void> resumed() => _autoOpen();

  Future<void> _autoOpen() async {
    if (_role == EngineRole.touchpad || !_settings.autoOpen || showing) return;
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

  /// Brings the desktop back to the phone. It stays there until the monitor
  /// is plugged in again or opened by hand.
  Future<void> close() async {
    if (_role == EngineRole.touchpad) {
      // The desktop's own model remembers what this person chose.
      link.send(const ReturnRequested());
      return;
    }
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

  /// Dims the phone's screen under the dark touchpad.
  void dim({required bool on}) => unawaited(service.dimScreen(on));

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

  /// Tells the other engine the shared preferences changed.
  void preferencesChanged() {
    if (showing) link.send(const PreferencesChanged());
  }

  void _displaysChanged(List<MonitorDisplay> displays) {
    final attached = {for (final d in displays) d.id};
    // Unplugged, a monitor's choice is forgotten.
    _dismissed.retainWhere(attached.contains);
    _hushed.retainWhere(attached.contains);
    _displays = displays;
    _sync();
    unawaited(_autoOpen());
  }

  void _sessionChanged(int? id) {
    final was = _openOn;
    _openOn = id;
    _arrived = id != null;
    if (id == null) _openedOnPhone = false;
    if (id == null && was != null) {
      // Whoever ended it, it doesn't open there again by itself while the
      // monitor stays plugged in.
      _dismissed.add(was);
      // The session can end before the system tells of the unplugging.
      unawaited(_endedOn(was, _nameOf(was)));
    }
    _sync();
  }

  Future<void> _endedOn(int id, String? name) async {
    final displays = await service.displays();
    if (_disposed || showing || displays.any((d) => d.id == id)) return;
    _problem = MonitorProblem.unplugged;
    _problemName = name ?? _problemName;
    _sync();
  }

  void _received(MonitorMessage message) {
    switch (message) {
      case MonitorState(:final typing):
        _typing = typing;
        _sync();
      case MonitorSettingsChanged():
        unawaited(_reloadSettings());
      case ReturnRequested() when _role == EngineRole.desktop:
        unawaited(close());
      default:
    }
  }

  /// Settings saved new monitor settings in the other engine.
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
