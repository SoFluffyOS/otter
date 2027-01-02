import 'package:flutter/foundation.dart';
import 'package:otter_display/src/messages.g.dart';
import 'package:otter_display/src/pigeon_display_service.dart';
import 'package:otter_display/src/unsupported_display_service.dart';

/// Monitors attached to the phone, the desktop's way to one of them and back,
/// and a line between the desktop's engine and the touchpad's.
abstract interface class DisplayService {
  /// The service for this platform: real on Android, empty elsewhere.
  factory DisplayService.forPlatform() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? PigeonDisplayService()
      : const UnsupportedDisplayService();

  /// Whether this platform can have monitors at all.
  bool get isSupported;

  /// What this engine shows.
  Future<EngineRole> role();

  /// The monitors attached now.
  Future<List<MonitorDisplay>> displays();

  /// The monitors, each time they change.
  Stream<List<MonitorDisplay>> get displayChanges;

  /// Takes the desktop to the monitor with [id].
  Future<OpenOutcome> open(int id);

  /// Brings the desktop back to the phone.
  Future<void> close();

  /// The monitor the desktop is on or about to be, or null.
  Future<int?> openDisplay();

  /// The monitor the desktop is on, each time it gets there or leaves.
  Stream<int?> get sessionChanges;

  /// Gives [message] to the other engine, if it runs.
  Future<void> send(String message);

  /// What the other engine sends.
  Stream<String> get messages;

  /// Keeps this engine's screen on while [on].
  Future<void> keepScreenOn(bool on);

  /// Dims this engine's screen as far as it goes while [on], and hides the
  /// system's bars, which would stay lit. Both come back after.
  Future<void> dimScreen(bool on);
}
