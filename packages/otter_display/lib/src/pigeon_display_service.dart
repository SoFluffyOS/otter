import 'dart:async';

import 'package:otter_display/src/display_service.dart';
import 'package:otter_display/src/messages.g.dart';

/// [DisplayService] over the Android plugin.
class PigeonDisplayService implements DisplayService, DisplayFlutterApi {
  PigeonDisplayService({DisplayHostApi? host})
    : _host = host ?? DisplayHostApi() {
    DisplayFlutterApi.setUp(this);
  }

  final DisplayHostApi _host;
  final _displays = StreamController<List<MonitorDisplay>>.broadcast();
  final _sessions = StreamController<int?>.broadcast();
  final _messages = StreamController<String>.broadcast();

  @override
  bool get isSupported => true;

  @override
  Future<EngineRole> role() => _host.role();

  @override
  Future<List<MonitorDisplay>> displays() => _host.displays();

  @override
  Stream<List<MonitorDisplay>> get displayChanges => _displays.stream;

  @override
  Future<OpenOutcome> open(int id) => _host.open(id);

  @override
  Future<void> close() => _host.close();

  @override
  Future<int?> openDisplay() async => _id(await _host.openDisplay());

  @override
  Stream<int?> get sessionChanges => _sessions.stream;

  @override
  Future<void> send(String message) => _host.send(message);

  @override
  Stream<String> get messages => _messages.stream;

  @override
  Future<void> keepScreenOn(bool on) => _host.keepScreenOn(on);

  @override
  Future<void> dimScreen(bool on) => _host.dimScreen(on);

  @override
  void displaysChanged(List<MonitorDisplay> displays) =>
      _displays.add(displays);

  @override
  void sessionChanged(int displayId) => _sessions.add(_id(displayId));

  @override
  void received(String message) => _messages.add(message);

  static int? _id(int id) => id < 0 ? null : id;
}
