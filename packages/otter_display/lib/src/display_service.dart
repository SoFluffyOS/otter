import 'package:flutter/foundation.dart';
import 'package:otter_display/src/messages.g.dart';
import 'package:otter_display/src/pigeon_display_service.dart';
import 'package:otter_display/src/unsupported_display_service.dart';

/// Monitors attached to the phone, the second desktop on one of them, and a
/// line between the phone's engine and the monitor's.
abstract interface class DisplayService {
  /// The service for this platform: real on Android, empty elsewhere.
  factory DisplayService.forPlatform() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? PigeonDisplayService()
      : const UnsupportedDisplayService();

  /// Whether this platform can have monitors at all.
  bool get isSupported;

  /// Which screen this engine draws on.
  Future<EngineRole> role();

  /// The monitors attached now.
  Future<List<MonitorDisplay>> displays();

  /// The monitors, each time they change.
  Stream<List<MonitorDisplay>> get displayChanges;

  /// Opens the second desktop on the monitor with [id].
  Future<OpenOutcome> open(int id);

  /// Closes the second desktop.
  Future<void> close();

  /// The monitor the second desktop shows on, or null.
  Future<int?> openDisplay();

  /// The monitor the second desktop shows on, each time it opens or closes.
  Stream<int?> get sessionChanges;

  /// Gives [message] to the other engine, if it runs.
  Future<void> send(String message);

  /// What the other engine sends.
  Stream<String> get messages;

  /// Keeps this engine's screen on while [on].
  Future<void> keepScreenOn(bool on);
}
