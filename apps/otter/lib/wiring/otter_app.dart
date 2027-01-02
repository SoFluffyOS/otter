import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter/wiring/any_of.dart';
import 'package:otter/wiring/background_installs.dart';
import 'package:otter/wiring/file_work.dart';
import 'package:otter/wiring/held_mouse.dart';
import 'package:otter/wiring/linux_notices.dart';
import 'package:otter/wiring/media_keys.dart';
import 'package:otter/wiring/phone_pages.dart';
import 'package:otter/wiring/platform_clipboard.dart';
import 'package:otter/wiring/platform_files.dart';
import 'package:otter/wiring/platform_microphone.dart';
import 'package:otter/wiring/platform_volume.dart';
import 'package:otter/wiring/platform_wallpaper.dart';
import 'package:otter/wiring/process_limit.dart';
import 'package:otter/wiring/program_apps.dart';
import 'package:otter/wiring/running_programs.dart';
import 'package:otter/wiring/screen_on.dart';
import 'package:otter/wiring/screenshots.dart';
import 'package:otter/wiring/update_notice.dart';
import 'package:otter_android_apps/otter_android_apps.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_monitor/otter_monitor.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_updates/otter_updates.dart';
import 'package:otter_windows_apps/otter_windows_apps.dart';

/// Owns one desktop and its persistence adapter for the lifetime of the app.
///
/// [monitor] offers a monitor and takes the desktop there and back. In the
/// phone's engine, which only runs meanwhile, it shows the touchpad.
class OtterApp extends StatefulWidget {
  const OtterApp({
    super.key,
    required this.storage,
    this.battery,
    this.volume,
    this.screenshots,
    this.files,
    this.notes,
    this.wallpaper,
    this.monitor,
    this.runtime,
    this.processLimit,
    this.microphone,
    this.linuxApps,
    this.windowLibraries,
    this.linuxNotifications,
    this.linuxMedia,
    this.linuxAppearance,
    this.windowsApps,
    this.windows,
    this.androidApps,
    this.backup,
    this.updates,
    this.clipboard,
  });

  final DesktopStorage storage;
  final BatteryBackend? battery;

  /// The device's volume, in the notification panel. Null leaves it out.
  final PlatformVolume? volume;

  /// Keeps pictures of the desktop. Null leaves them to the system.
  final Screenshots? screenshots;

  /// The device storage Files shows. Null shows the bundled samples.
  final PlatformFiles? files;

  /// Where notes are kept. Null keeps them in memory.
  final NoteStore? notes;

  /// Where a picture wallpaper is kept. Null offers only the built-in ones.
  final PlatformWallpaper? wallpaper;

  /// The attached monitors. Null where there are none.
  final MonitorViewModel? monitor;

  /// What the Terminal runs commands with. Null leaves the Terminal out.
  final LinuxRuntime? runtime;

  /// The device's limit on the processes of programs. Null where there is
  /// none.
  final ProcessLimit? processLimit;

  /// The device's microphone, which Linux programs can have. Null where
  /// they can't.
  final PlatformMicrophone? microphone;

  /// Linux programs' windows, shown as Otter windows. Null leaves them out.
  final LinuxApps? linuxApps;

  /// The libraries Linux programs with windows need, offered in Settings →
  /// Linux beside [linuxApps].
  final WindowLibraries? windowLibraries;

  /// What the programs of [linuxApps] tell the person, shown in the
  /// notification panel.
  final LinuxNotifications? linuxNotifications;

  /// What the programs of [linuxApps] play, shown with its controls.
  final LinuxMedia? linuxMedia;

  /// Tells the programs of [linuxApps] whether Otter is light or dark.
  final LinuxAppearance? linuxAppearance;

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

  /// Otter's own new versions. Null leaves them out, as in a browser, which
  /// always gets the newest.
  final UpdatesViewModel? updates;

  /// The texts copied last, to paste one again. Null leaves them out.
  final PlatformClipboardHistory? clipboard;

  @override
  State<OtterApp> createState() => _OtterAppState();
}

class _OtterAppState extends State<OtterApp> {
  late final _programs = ProgramApps(
    linux: widget.linuxApps,
    windows: widget.windowsApps,
    android: widget.androidApps,
  );

  List<FileProgram> _filePrograms(FileRef file) =>
      switch (file.source.pathOf(file.id)) {
        final path? => [
          ...?widget.files?.programsFor(file),
          ...?widget.linuxApps?.programsFor(path),
          ...?widget.windowsApps?.programsFor(path),
        ],
        null => const [],
      };

  /// A Windows program runs in Windows, and any other file opens where the
  /// system says. One that nothing there knows opens with the first Linux
  /// program for it.
  Future<bool> _openFile(FileRef file) async {
    if (file.source.pathOf(file.id) case final path?
        when widget.windowsApps != null && WindowsApps.runs(path)) {
      // The click that opens it brings Files to the front first.
      await Future<void>.value();
      if (widget.windowsApps!.installed()) {
        return widget.windowsApps!.openFile(path);
      }
      // Where to install Windows.
      _model.openSettings('windows');
      return true;
    }
    if (await widget.files?.open(file) ?? false) return true;
    if (widget.linuxApps == null || opensInOtter(file)) return false;
    final path = file.source.pathOf(file.id);
    final program = path == null
        ? null
        : widget.linuxApps!.programsFor(path).firstOrNull;
    return program != null && await program.open() == null;
  }

  late final _model = DesktopViewModel(
    widget.storage,
    battery: widget.battery,
    sources: widget.files?.sources,
    openFile: _openFile,
    filePrograms: _filePrograms,
    shareFiles: widget.files?.share,
    noteStore: widget.notes,
    runtime: widget.runtime,
    moreApps: _programs,
    keepsClipboard: widget.clipboard != null,
    keepsScreenshots: widget.screenshots != null,
    settingsSections: [
      if (widget.monitor case final monitor?) monitorSettingsSection(monitor),
      if (_linux case final linux?)
        linuxSettingsSection(
          linux,
          windows: widget.windowLibraries,
          limit: widget.processLimit,
        ),
      if (widget.windows case final windows?) windowsSettingsSection(windows),
      if (widget.androidApps case final android?)
        androidSettingsSection(android.link),
      if (widget.backup case final backup?) backupSettingsSection(backup),
      if (widget.updates case final updates?) updatesSettingsSection(updates),
    ],
  );

  /// Debian beside the device's tools, where PRoot is available.
  RuntimeViewModel? get _linux => switch (widget.runtime) {
    final RuntimeViewModel linux => linux,
    _ => null,
  };
  late final AppLifecycleListener _lifecycle;
  BackgroundInstalls? _installs;
  late final _fileWork = FileWork(_model.fileWorkspace);
  PhonePages? _phone;
  HeldMouse? _heldMouse;
  ScreenOn? _screenOn;

  /// Whether a game holds the mouse, in Linux, in Windows or on the phone.
  late final _mouseHeld = AnyOf([
    ?widget.linuxApps?.compositor.mouseHeld,
    ?widget.windowsApps?.mouseHeld,
    ?widget.androidApps?.mouseHeld,
  ]);
  UpdateNotice? _updateNotice;
  LinuxNotices? _linuxNotices;
  LimitNotice? _limitNotice;
  MicrophoneNotice? _microphoneNotice;
  MediaKeys? _mediaKeys;
  RunningPrograms? _running;
  StreamSubscription<MonitorMessage>? _reloads;

  @override
  void initState() {
    super.initState();
    widget.files?.attach(_model.fileWorkspace);
    final monitor = widget.monitor;
    _model.onPreferencesSaved = monitor?.preferencesChanged;
    if (monitor != null) {
      _reloads = monitor.link.messages.listen((message) {
        if (message is PreferencesChanged) {
          unawaited(_model.reloadPreferences());
        }
      });
      monitor.addListener(_changeScreen);
      unawaited(monitor.start());
    }
    if (PhonePages.isSupported) {
      _phone = PhonePages(
        onOpened: () => monitor?.openedOnPhone = true,
        onBack: () {
          monitor?.openedOnPhone = false;
          _returned();
        },
      );
    }
    if (HeldMouse.isSupported) _heldMouse = HeldMouse(_mouseHeld);
    if (widget.linuxApps case final programs? when ScreenOn.isSupported) {
      _screenOn = ScreenOn(programs.compositor.keepsAwake);
    }
    if (BackgroundInstalls.isSupported) {
      _installs = BackgroundInstalls([
        if (_linux case final linux?)
          (linux, () => linuxNotice(linux), ask: true),
        if (widget.windows case final windows?)
          (windows, () => windowsNotice(windows), ask: true),
        (_fileWork, () => _fileWork.notice, ask: false),
      ]);
    }
    if (RunningPrograms.isSupported) {
      _running = RunningPrograms(_runsPrograms);
    }
    unawaited(_linux?.load());
    unawaited(widget.windows?.load());
    unawaited(widget.backup?.load());
    if (widget.updates case final updates?) {
      _updateNotice = UpdateNotice(updates, _model);
      unawaited(updates.start());
    }
    if ((widget.linuxNotifications, widget.linuxApps) case (
      final notifications?,
      final programs?,
    )) {
      _linuxNotices = LinuxNotices(notifications, programs, _model);
    }
    if (widget.processLimit case final limit?) {
      _limitNotice = LimitNotice(limit, _model);
    }
    if (widget.microphone case final microphone?) {
      _microphoneNotice = MicrophoneNotice(microphone.listening, _model);
    }
    if (widget.linuxMedia case final media?) _mediaKeys = MediaKeys(media);
    if (widget.linuxAppearance != null) {
      _model.preferences.addListener(_tellAppearance);
      // The desktop reads the system's own theme as it first shows.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tellAppearance();
      });
    }
    _programs.attach(_model.controller);
    unawaited(widget.androidApps?.link.start());
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _returned();
        unawaited(widget.monitor?.resumed());
      },
      onInactive: _flush,
      onPause: _flush,
      onDetach: _end,
    );
  }

  /// Whether a command or a program is running that the person wants to go on
  /// while they are in another app.
  bool _runsPrograms() =>
      _model.runsCommands ||
      (widget.linuxApps?.compositor.windows.isNotEmpty ?? false) ||
      (widget.windowsApps?.session.windows.isNotEmpty ?? false);

  void _tellAppearance() {
    final DesktopPreferences(:dark, :accent) = _model.preferences;
    widget.linuxAppearance?.follow(dark: dark, accent: accent);
  }

  void _changeScreen() {
    final monitor = widget.monitor;
    final onMonitor = monitor?.onMonitor ?? false;
    _model.changeScreen(monitor: onMonitor);
    _model.preferences.secondWallpaper =
        onMonitor && monitor!.settings.ownWallpaper;
    widget.androidApps?.link.onMonitor = onMonitor;
  }

  /// The person comes back from another app or the system's settings.
  void _returned() {
    unawaited(_resumed());
    // Apps may have been installed or removed.
    unawaited(widget.androidApps?.link.refresh());
    unawaited(widget.updates?.checkIfDue());
    // Its switch is in the system's settings.
    unawaited(widget.processLimit?.check());
  }

  Future<void> _resumed() async {
    // Access may have been allowed in system settings meanwhile.
    await widget.files?.recheck();
    // The other screen's desktop may have installed or removed Debian. It
    // also offers the folders there is access to.
    await _linux?.load();
  }

  void _flush() {
    _fileWork.leaving();
    _model.keepSession();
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
    _running?.dispose();
    _fileWork.dispose();
    _phone?.dispose();
    _heldMouse?.dispose();
    _mouseHeld.dispose();
    _updateNotice?.dispose();
    _linuxNotices?.dispose();
    _limitNotice?.dispose();
    widget.processLimit?.dispose();
    _microphoneNotice?.dispose();
    widget.microphone?.dispose();
    _mediaKeys?.dispose();
    _screenOn?.dispose();
    widget.updates?.dispose();
    widget.clipboard?.dispose();
    widget.volume?.dispose();
    widget.monitor?.removeListener(_changeScreen);
    _model.preferences.removeListener(_tellAppearance);
    unawaited(_reloads?.cancel());
    _model.dispose();
    super.dispose();
  }

  /// The desktop keeps its windows and drafts as it goes from the phone's
  /// frame to the monitor's.
  final _desktop = GlobalKey();

  Widget _withMonitor(Widget child) {
    final monitor = widget.monitor;
    if (monitor == null) return child;
    final desktop = KeyedSubtree(key: _desktop, child: child);
    return ListenableBuilder(
      listenable: monitor,
      builder: (context, _) => monitor.onMonitor
          ? MonitorFrame(
              link: monitor.link,
              mouseHeld: _mouseHeld,
              onCommand: _model.runCommand,
              child: Stack(
                children: [
                  desktop,
                  Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: MonitorBanner(monitor: monitor),
                    ),
                  ),
                ],
              ),
            )
          : Stack(
              children: [
                // The desktop beside the monitor keeps its windows and drafts
                // while the touchpad covers it.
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model.preferences,
    child: _withMonitor(
      OtterDesktop(
        model: _model,
        wallpaperStore: widget.wallpaper?.store,
        monitorWallpaperStore: widget.wallpaper?.monitor,
        chooseWallpaper: widget.wallpaper?.choose,
        moreIcons: _programs.icon,
        media: widget.linuxMedia,
        sound: widget.volume,
        onScreenshot: switch ((widget.screenshots, widget.files)) {
          (final screenshots?, final files?) => (image) => unawaited(
            screenshots.keep(image, _model, source: files.sources.first.id),
          ),
          _ => null,
        },
        clipboard: widget.clipboard,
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
            ...updatesL10nDelegates,
          ],
          style: _model.preferences.style,
          background: background,
          home: desktop!,
        ),
      );
    },
  );
}
