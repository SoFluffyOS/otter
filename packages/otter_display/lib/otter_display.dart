/// Finds monitors attached to an Android phone, opens a second Otter
/// desktop on one, and carries messages between the phone's engine and the
/// monitor's. Other platforms have no monitors to offer.
library;

export 'package:otter_display/src/display_service.dart';
export 'package:otter_display/src/messages.g.dart'
    show EngineRole, MonitorDisplay, OpenOutcome;
export 'package:otter_display/src/pigeon_display_service.dart';
export 'package:otter_display/src/unsupported_display_service.dart';
