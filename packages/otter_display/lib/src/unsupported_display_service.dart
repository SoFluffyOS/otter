import 'package:otter_display/src/display_service.dart';
import 'package:otter_display/src/messages.g.dart';

/// [DisplayService] where there are no monitors to offer: Otter's own
/// window on a computer, or a browser tab.
class UnsupportedDisplayService implements DisplayService {
  const UnsupportedDisplayService();

  @override
  bool get isSupported => false;

  @override
  Future<EngineRole> role() async => EngineRole.desktop;

  @override
  Future<List<MonitorDisplay>> displays() async => const [];

  @override
  Stream<List<MonitorDisplay>> get displayChanges => const Stream.empty();

  @override
  Future<OpenOutcome> open(int id) async => OpenOutcome.gone;

  @override
  Future<void> close() async {}

  @override
  Future<int?> openDisplay() async => null;

  @override
  Stream<int?> get sessionChanges => const Stream.empty();

  @override
  Future<void> send(String message) async {}

  @override
  Stream<String> get messages => const Stream.empty();

  @override
  Future<void> keepScreenOn(bool on) async {}

  @override
  Future<void> dimScreen(bool on) async {}
}
