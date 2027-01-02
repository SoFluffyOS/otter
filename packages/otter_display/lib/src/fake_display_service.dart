import 'dart:async';

import 'package:otter_display/src/display_service.dart';
import 'package:otter_display/src/messages.g.dart';

/// A [DisplayService] for tests. Attach and remove monitors, link two fakes
/// as the desktop's and the touchpad's engines, and read what was sent.
class FakeDisplayService implements DisplayService {
  FakeDisplayService({
    this.engine = EngineRole.desktop,
    List<MonitorDisplay>? monitors,
    this._openOn,
  }) : _monitors = [...?monitors];

  /// A monitor, as tests describe one.
  static MonitorDisplay monitor({
    int id = 2,
    String name = 'HDMI screen',
    int width = 1920,
    int height = 1080,
    bool canOpen = true,
  }) => MonitorDisplay(
    id: id,
    name: name,
    width: width,
    height: height,
    densityDpi: 160,
    refreshRate: 60,
    canOpen: canOpen,
  );

  final EngineRole engine;
  final List<MonitorDisplay> _monitors;
  final _displays = StreamController<List<MonitorDisplay>>.broadcast(
    sync: true,
  );
  final _sessions = StreamController<int?>.broadcast(sync: true);
  final _messages = StreamController<String>.broadcast(sync: true);

  /// The other engine's fake, once [link]ed.
  FakeDisplayService? other;

  /// Every message this engine sent.
  final sent = <String>[];

  /// What [open] answers instead of opening, when set.
  OpenOutcome? refuse;

  /// Whether the screen is kept on.
  bool screenOn = false;

  /// Whether the screen is as dim as it goes.
  bool screenDim = false;

  int? _openOn;

  /// Links [desktop] and [touchpad] so each receives what the other sends.
  static void link(FakeDisplayService desktop, FakeDisplayService touchpad) {
    desktop.other = touchpad;
    touchpad.other = desktop;
  }

  void attach(MonitorDisplay monitor) {
    _monitors.add(monitor);
    _displays.add(List.of(_monitors));
  }

  void remove(int id) {
    _monitors.removeWhere((m) => m.id == id);
    if (_openOn == id) _session(null);
    _displays.add(List.of(_monitors));
  }

  /// Drops a monitor from the list while its session goes on, as for the
  /// moment before the system tells of the end.
  void forget(int id) {
    _monitors.removeWhere((m) => m.id == id);
    _displays.add(List.of(_monitors));
  }

  void _session(int? id) {
    _openOn = id;
    _sessions.add(id);
  }

  @override
  bool get isSupported => true;

  @override
  Future<EngineRole> role() async => engine;

  @override
  Future<List<MonitorDisplay>> displays() async => List.of(_monitors);

  @override
  Stream<List<MonitorDisplay>> get displayChanges => _displays.stream;

  @override
  Future<OpenOutcome> open(int id) async {
    if (refuse case final outcome?) return outcome;
    if (!_monitors.any((m) => m.id == id)) return OpenOutcome.gone;
    if (_openOn == id) return OpenOutcome.alreadyOpen;
    _session(id);
    return OpenOutcome.opened;
  }

  @override
  Future<void> close() async => _session(null);

  @override
  Future<int?> openDisplay() async => _openOn;

  @override
  Stream<int?> get sessionChanges => _sessions.stream;

  @override
  Future<void> send(String message) async {
    sent.add(message);
    other?._messages.add(message);
  }

  @override
  Stream<String> get messages => _messages.stream;

  /// Delivers [message] as if the other engine sent it.
  void deliver(String message) => _messages.add(message);

  @override
  Future<void> keepScreenOn(bool on) async => screenOn = on;

  @override
  Future<void> dimScreen(bool on) async => screenDim = on;
}
