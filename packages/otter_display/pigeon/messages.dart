import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'otter_display',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut: 'android/src/main/kotlin/dev/sofluffy/otter_display/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'dev.sofluffy.otter_display'),
  ),
)
/// Which screen an engine draws on.
enum EngineRole { phone, monitor }

/// What opening a desktop on a monitor came to.
enum OpenOutcome {
  /// The desktop opens on the monitor.
  opened,

  /// It was already open there.
  alreadyOpen,

  /// The system does not let Otter show a window there.
  notAllowed,

  /// The monitor went away.
  gone,
}

/// A screen other than the phone's own.
class MonitorDisplay {
  MonitorDisplay({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.densityDpi,
    required this.refreshRate,
    required this.canOpen,
  });

  int id;
  String name;

  /// Pixels across and down, as the monitor is set up now.
  int width;
  int height;
  int densityDpi;
  double refreshRate;

  /// Whether the system lets Otter open a window on it.
  bool canOpen;
}

@HostApi()
abstract class DisplayHostApi {
  /// Which screen this engine draws on.
  EngineRole role();

  /// The monitors attached now.
  List<MonitorDisplay> displays();

  /// Opens the second desktop on the monitor with [displayId].
  OpenOutcome open(int displayId);

  /// Closes the second desktop, wherever it is.
  void close();

  /// The monitor the second desktop is open on, or -1.
  int openDisplay();

  /// Gives [message] to the other engine, if it runs.
  void send(String message);

  /// Keeps this engine's screen on while [on].
  void keepScreenOn(bool on);
}

@FlutterApi()
abstract class DisplayFlutterApi {
  /// The attached monitors changed.
  void displaysChanged(List<MonitorDisplay> displays);

  /// The second desktop opened on [displayId], or closed with -1.
  void sessionChanged(int displayId);

  /// The other engine sent [message].
  void received(String message);
}
