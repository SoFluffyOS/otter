import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/background_installs.dart';
import 'package:otter/wiring/platform_files.dart';
import 'package:otter/wiring/platform_monitor_preferences.dart';
import 'package:otter/wiring/platform_wallpaper.dart';
import 'package:otter/wiring/program_apps.dart';
import 'package:otter_android_apps/otter_android_apps.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_monitor/otter_monitor.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

/// Owns one desktop and its persistence adapter for the lifetime of the app.
///
/// On the phone, [monitor] offers a monitor and, while Otter shows there,
/// turns the phone into its touchpad. On the monitor, [monitorLink] carries
/// the touchpad and keyboard in and tells the phone when preferences change.
class OtterApp extends StatefulWidget {
  const OtterApp({
    super.key,
    required this.storage,
    this.battery,
    this.files,
    this.notes,
    this.wallpaper,
    this.monitor,
    this.monitorLink,
    this.runtime,
    this.linuxApps,
    this.windowLibraries,
    this.windowsApps,
    this.windows,
    this.androidApps,
    this.backup,
  });

  final DesktopStorage storage;
  final BatteryBackend? battery;

  /// The device storage Files shows. Null shows the bundled samples.
  final PlatformFiles? files;

  /// Where notes are kept. Null keeps them in memory.
  final NoteStore? notes;

  /// Where a picture wallpaper is kept. Null offers only the built-in ones.
  final PlatformWallpaper? wallpaper;

  /// The phone's view of attached monitors. Null where there are none.
  final MonitorViewModel? monitor;

  /// The line to the phone, when this desktop is the one on a monitor.
  final MonitorLink? monitorLink;

  /// What the Terminal runs commands with. Null leaves the Terminal out.
  final LinuxRuntime? runtime;

  /// Linux programs' windows, shown as Otter windows. Null leaves them out.
  final LinuxApps? linuxApps;

  /// The libraries Linux programs with windows need, offered in Settings →
  /// Linux beside [linuxApps].
  final WindowLibraries? windowLibraries;

  /// Windows programs' windows, shown as Otter windows. Null leaves them
  /// out.
  final WindowsApps? windowsApps;

  /// Windows itself, installed and removed in Settings → Windows.
  final WindowsViewModel? windows;

  /// The phone's apps, shown as Otter windows. Null leaves them out.
  final AndroidApps? androidApps;

  /// Whether the system's backup takes notes and settings along. Null leaves
  /// the page out, where there is no such backup.
  final BackupChoice? backup;

  @override
  State<OtterApp> createState() => _OtterAppState();
}

class _OtterAppState extends State<OtterApp> {
  /// The monitor settings as the monitor's desktop sees them.
  late final _remoteSettings = switch (widget.monitorLink) {
    final link? => RemoteMonitorSettings(PlatformMonitorPreferences(), link),
    null => null,
  };
  MonitorSettingsSource? get _monitorSettings =>
      widget.monitor ?? _remoteSettings;
  late final _programs = ProgramApps(
    linux: widget.linuxApps,
    windows: widget.windowsApps,
    android: widget.androidApps,
  );
  late final _model = DesktopViewModel(
    widget.storage,
    battery: widget.battery,
    sources: widget.files?.sources,
    openFile: widget.files?.open,
    noteStore: widget.notes,
    runtime: widget.runtime,
    moreApps: _programs,
    settingsSections: [
      if (_monitorSettings case final source?) monitorSettingsSection(source),
      if (_linux case final linux?)
        linuxSettingsSection(linux, windows: widget.windowLibraries),
      if (widget.windows case final windows?) windowsSettingsSection(windows),
      if (widget.androidApps case final android?)
        androidSettingsSection(android.link),
      if (widget.backup case final backup?) backupSettingsSection(backup),
    ],
  );

  /// Debian beside the device's tools, where PRoot is available.
  RuntimeViewModel? get _linux => switch (widget.runtime) {
    final RuntimeViewModel linux => linux,
    _ => null,
  };
  late final AppLifecycleListener _lifecycle;
  BackgroundInstalls? _installs;
  StreamSubscription<MonitorMessage>? _reloads;

  @override
  void initState() {
    super.initState();
    widget.files?.attach(_model.fileWorkspace);
    final monitor = widget.monitor;
    final link = widget.monitorLink;
    _model.onPreferencesSaved = switch ((monitor, link)) {
      (final MonitorViewModel m, _) => m.preferencesChanged,
      (_, final MonitorLink l) => () => l.send(const PreferencesChanged()),
      _ => null,
    };
    if (monitor != null) {
      _reloads = monitor.link.messages.listen((message) {
        if (message is PreferencesChanged) {
          unawaited(_model.reloadPreferences());
        }
      });
      unawaited(monitor.start());
    }
    if (BackgroundInstalls.isSupported) {
      _installs = BackgroundInstalls([
        if (_linux case final linux?) (linux, () => linuxNotice(linux)),
        if (widget.windows case final windows?)
          (windows, () => windowsNotice(windows)),
      ]);
    }
    unawaited(_linux?.load());
    unawaited(widget.windows?.load());
    unawaited(widget.backup?.load());
    _programs.attach(_model.controller);
    unawaited(widget.androidApps?.link.start());
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(_resumed());
        unawaited(widget.monitor?.resumed());
        // Apps may have been installed or removed.
        if (widget.androidApps?.link case final link? when link.connected) {
          unawaited(link.refresh());
        }
      },
      onInactive: _flush,
      onPause: _flush,
      onDetach: _end,
    );
  }

  Future<void> _resumed() async {
    // Access may have been allowed in system settings meanwhile.
    await widget.files?.recheck();
    // The other screen's desktop may have installed or removed Debian. It
    // also offers the folders there is access to.
    await _linux?.load();
  }

  void _flush() {
    unawaited(_model.storage.flush());
    unawaited(_model.flushNotes());
  }

  /// Otter is closing, such as swiped away. Its processes don't end with
  /// it, and nobody could reach the Windows that runs on.
  void _end() {
    _flush();
    if (widget.windowsApps case final windows?) {
      unawaited(windows.session.stop());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _installs?.dispose();
    unawaited(_reloads?.cancel());
    _model.dispose();
    _remoteSettings?.dispose();
    super.dispose();
  }

  Widget _withMonitor(Widget desktop) {
    final monitor = widget.monitor;
    if (monitor != null) {
      return ListenableBuilder(
        listenable: monitor,
        builder: (context, _) => Stack(
          children: [
            // The phone's own desktop keeps its windows and drafts while the
            // touchpad covers it.
            Offstage(offstage: monitor.touchpad, child: desktop),
            if (monitor.touchpad)
              TouchpadPage(monitor: monitor)
            else
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: MonitorBanner(monitor: monitor),
              ),
          ],
        ),
      );
    }
    final link = widget.monitorLink;
    if (link == null) return desktop;
    return MonitorFrame(
      link: link,
      onCommand: _model.runCommand,
      onPreferencesChanged: () => unawaited(_model.reloadPreferences()),
      child: desktop,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model.preferences,
    child: _withMonitor(
      OtterDesktop(
        model: _model,
        wallpaperStore: widget.wallpaper?.store,
        chooseWallpaper: widget.wallpaper?.choose,
        moreIcons: _programs.icon,
      ),
    ),
    builder: (context, desktop) {
      final (background, bars) = switch (_model.preferences.dark) {
        true => (const Color(0xff090e28), SystemUiOverlayStyle.light),
        false => (const Color(0xfff2f2f7), SystemUiOverlayStyle.dark),
      };
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: bars,
        child: DesktopApp(
          title: 'Otter',
          language: _model.preferences.language,
          localizationsDelegates: [
            ...otterDesktopL10nDelegates,
            ...runtimeL10nDelegates,
            ...monitorL10nDelegates,
            ...linuxAppsL10nDelegates,
            ...windowsAppsL10nDelegates,
            ...androidAppsL10nDelegates,
          ],
          style: _model.preferences.style,
          background: background,
          home: desktop!,
        ),
      );
    },
  );
}
