import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_runtime/services/debian/install_types.dart';
import 'package:otter_runtime/services/debian/package_index.dart';
import 'package:otter_runtime/services/graphics_server.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/shared_folders.dart';
import 'package:otter_runtime/services/terminal_session.dart';
import 'package:otter_runtime/view_models/debian_updates.dart';

/// Where the runtime choice lives. The app hands one over, so this module
/// needs no storage plugin of its own.
abstract interface class RuntimePreferences {
  Future<String?> read();

  Future<void> write(String snapshot);
}

/// [RuntimePreferences] that last as long as the app.
class MemoryRuntimePreferences implements RuntimePreferences {
  MemoryRuntimePreferences([this.snapshot]);

  String? snapshot;

  @override
  Future<String?> read() async => snapshot;

  @override
  Future<void> write(String snapshot) async => this.snapshot = snapshot;
}

/// The device's permission for its microphone, which the app asks for.
abstract interface class MicrophoneAccess {
  /// Asks the person, unless they allowed it already. Whether Otter may
  /// record now.
  Future<bool> ask();

  /// Opens the page of the device's settings with Otter's permissions: after
  /// two refusals, Android no longer asks.
  Future<void> openSettings();
}

/// A runtime that hands each new Terminal the runtime chosen at that
/// moment. A Terminal keeps the one it started with.
abstract interface class RuntimeSelection implements LinuxRuntime {
  LinuxRuntime get selected;

  /// Done once [selected] is known, while the device is still being looked
  /// at, as when Otter starts. Null once it is.
  Future<void>? get looking;
}

/// Where Debian stands on this device.
sealed class DebianStatus {
  const DebianStatus();
}

/// Not installed. [plan] is filled once Debian's index was read, so the
/// person sees the sizes before agreeing.
class DebianAbsent extends DebianStatus {
  const DebianAbsent([this.plan]);

  final DebianPlan? plan;
}

/// Reading Debian's index to work out what to fetch.
class DebianPlanning extends DebianStatus {
  const DebianPlanning();
}

class DebianInstalling extends DebianStatus {
  const DebianInstalling(this.plan, this.progress);

  final DebianPlan plan;
  final InstallProgress progress;
}

class DebianInstalled extends DebianStatus {
  const DebianInstalled(this.info);

  final DebianInfo info;
}

class DebianRemoving extends DebianStatus {
  const DebianRemoving();
}

/// The last attempt went wrong; nothing was left behind.
class DebianFailed extends DebianStatus {
  const DebianFailed(
    this.problem, {
    this.subject = '',
    this.details = '',
    this.removing = false,
  });

  final InstallProblem problem;

  /// What [problem] names, such as a package or an exit code.
  final String subject;

  /// What went wrong in the system's own words.
  final String details;

  /// What the person reads, in the language on screen.
  String get message => problem.describe(subject);

  /// Removing failed, so some of Debian may still be there.
  final bool removing;
}

/// The device's own tools, Debian once it is installed, and which of the
/// two a new Terminal uses.
class RuntimeViewModel extends ChangeNotifier implements RuntimeSelection {
  RuntimeViewModel({
    required this.native,
    required this.debian,
    required this.installer,
    RuntimePreferences? preferences,
    this._hostFolders,
    this.graphics,
    this.microphone,
  }) : preferences = preferences ?? MemoryRuntimePreferences() {
    graphics?.addListener(_changed);
    updates.addListener(_changed);
  }

  /// The device's own tools.
  final LinuxRuntime native;

  /// Debian under PRoot, usable once installed.
  final LinuxRuntime debian;
  final LinuxInstaller installer;

  /// Updates Debian, once installed.
  late final updates = DebianUpdates(debian);
  final RuntimePreferences preferences;
  final HostFolders Function()? _hostFolders;

  /// Draws on the graphics chip for Debian's programs, where Otter can. The
  /// app starts it, in the one engine whose programs show windows.
  final GraphicsServer? graphics;

  /// Where Debian's programs can hear the device's microphone.
  final MicrophoneAccess? microphone;

  DebianStatus _status = const DebianAbsent();
  DebianStatus get status => _status;

  bool _useDebian = true;
  bool _sharpX11 = false;
  bool _useGraphics = false;
  bool _sandboxOff = false;
  bool _useMicrophone = false;
  bool _microphoneRefused = false;
  InstallCancel? _cancel;
  bool _disposed = false;

  /// Whether a new Terminal uses Debian once it is installed.
  bool get useDebian => _useDebian;

  /// Whether X11 programs draw for the screen's pixels: sharp, but small in
  /// a program that can't scale itself.
  bool get sharpX11 => _sharpX11;

  /// Whether Debian's programs draw on the graphics chip. Off until chosen:
  /// each chip has a driver of its own, and few have been tried.
  bool get useGraphics => _useGraphics;

  /// Whether Chromium, and what is built on it, starts without its sandbox.
  /// Off until chosen: a harmful page can then reach whatever Otter can.
  bool get sandboxOff => _sandboxOff;

  /// Whether Debian's programs can record. Off until chosen.
  bool get useMicrophone => _useMicrophone;

  /// The person wanted the microphone on, and the device doesn't allow it.
  bool get microphoneRefused => _microphoneRefused;

  bool get installed => _status is DebianInstalled;

  /// The device's folders Debian can have. They come and go, as with a
  /// memory card.
  HostFolders get hostFolders => _hostFolders?.call() ?? HostFolders.none;

  /// Paths, those of a card that is out of the phone included.
  final _shared = <String>{};

  /// The folders Debian has, for what starts from now on.
  Iterable<HostFolder> get shared => hostFolders.folders.where(isShared);

  bool isShared(HostFolder folder) => _shared.contains(folder.path);

  Future<void> setShared(HostFolder folder, {required bool shared}) async {
    final changed = shared
        ? _shared.add(folder.path)
        : _shared.remove(folder.path);
    if (!changed) return;
    _changed();
    await _save();
  }

  @override
  LinuxRuntime get selected => installed && _useDebian ? debian : native;

  /// Reads the choice and whether Debian is installed.
  Future<void> load() {
    final look = _load();
    _looking = look;
    return look.whenComplete(() {
      if (_looking == look) _looking = null;
    });
  }

  @override
  Future<void>? get looking => _looking;
  Future<void>? _looking;

  Future<void> _load() async {
    final snapshot = await preferences.read();
    if (snapshot != null) {
      try {
        final saved = jsonDecode(snapshot);
        if (saved case {'terminal': final String terminal}) {
          _useDebian = terminal != 'native';
        }
        if (saved case {'sharpX11': final bool sharp}) _sharpX11 = sharp;
        if (saved case {'graphics': final bool use}) _useGraphics = use;
        if (saved case {'sandboxOff': final bool off}) _sandboxOff = off;
        if (saved case {'microphone': final bool use}) _useMicrophone = use;
        _shared.clear();
        if (saved case {'shared': final List<Object?> paths}) {
          _shared.addAll(paths.whereType<String>());
        }
      } on FormatException {
        // A damaged snapshot keeps the default.
      }
    }
    if (_status is DebianAbsent || _status is DebianInstalled) {
      final info = await installer.installed();
      _status = info == null ? const DebianAbsent() : DebianInstalled(info);
    }
    _changed();
  }

  Future<void> setUseDebian(bool value) async {
    if (_useDebian == value) return;
    _useDebian = value;
    _changed();
    await _save();
  }

  Future<void> setSharpX11(bool value) async {
    if (_sharpX11 == value) return;
    _sharpX11 = value;
    _changed();
    await _save();
  }

  Future<void> setUseGraphics(bool value) async {
    if (_useGraphics == value) return;
    _useGraphics = value;
    _changed();
    await _save();
  }

  Future<void> setSandboxOff(bool value) async {
    if (_sandboxOff == value) return;
    _sandboxOff = value;
    _changed();
    await _save();
  }

  /// Turning it on asks for the device's permission, also when it is on and
  /// that went since, as it does when allowed only once.
  Future<void> setUseMicrophone(bool value) async {
    final allowed = value && (await microphone?.ask() ?? false);
    final refused = value && !allowed;
    if (_disposed ||
        (_useMicrophone == allowed && _microphoneRefused == refused)) {
      return;
    }
    _useMicrophone = allowed;
    _microphoneRefused = refused;
    _changed();
    await _save();
  }

  Future<void> _save() => preferences.write(
    jsonEncode({
      'terminal': _useDebian ? 'debian' : 'native',
      if (_shared.isNotEmpty) 'shared': [..._shared],
      if (_sharpX11) 'sharpX11': true,
      if (_useGraphics) 'graphics': true,
      if (_sandboxOff) 'sandboxOff': true,
      if (_useMicrophone) 'microphone': true,
    }),
  );

  /// Reads Debian's index, so the sizes can be shown before installing.
  Future<void> prepare() async {
    if (_status
        case DebianPlanning() || DebianInstalling() || DebianRemoving()) {
      return;
    }
    _status = const DebianPlanning();
    _changed();
    final cancel = _cancel = InstallCancel();
    try {
      final plan = await installer.plan(cancel: cancel);
      _status = DebianAbsent(plan);
    } on InstallCancelled {
      _status = const DebianAbsent();
    } on InstallFailed catch (error) {
      _status = DebianFailed(
        error.problem,
        subject: error.subject,
        details: error.details,
      );
    } on Object catch (error) {
      _status = _failed(error);
    } finally {
      _cancel = null;
    }
    _changed();
  }

  /// Fetches and sets up the plan [prepare] made.
  Future<void> install() async {
    final current = _status;
    if (current is! DebianAbsent) return;
    final plan = current.plan;
    if (plan == null) return;
    final cancel = _cancel = InstallCancel();
    _status = DebianInstalling(plan, (
      step: InstallStep.download,
      fraction: 0,
      activity: InstallActivity.starting,
      subject: '',
    ));
    _changed();
    try {
      final info = await installer.install(
        plan,
        cancel: cancel,
        onProgress: (progress) {
          if (_status is! DebianInstalling) return;
          _status = DebianInstalling(plan, progress);
          _changed();
        },
      );
      _status = DebianInstalled(info);
    } on InstallCancelled {
      _status = DebianAbsent(plan);
    } on InstallFailed catch (error) {
      _status = DebianFailed(
        error.problem,
        subject: error.subject,
        details: error.details,
      );
    } on Object catch (error) {
      _status = _failed(error);
    } finally {
      _cancel = null;
    }
    _changed();
  }

  /// Stops reading the index or installing. What was fetched is deleted.
  void cancel() => _cancel?.cancel();

  /// Deletes Debian and everything in it.
  Future<void> remove() async {
    if (_status is! DebianInstalled && _status is! DebianFailed) return;
    // apt still works in it.
    if (updates.running) return;
    updates.reset();
    _status = const DebianRemoving();
    _changed();
    try {
      await installer.remove();
      _status = const DebianAbsent();
    } on Object catch (error) {
      _status = DebianFailed(
        InstallProblem.remove,
        details: '$error',
        removing: true,
      );
    }
    _changed();
  }

  /// Puts a failed install behind, back to not installed.
  void dismiss() {
    if (_status case DebianFailed(removing: false)) {
      _status = const DebianAbsent();
      _changed();
    }
  }

  static DebianFailed _failed(Object error) => switch (error) {
    MissingPackageException(:final names) => DebianFailed(
      InstallProblem.missingPackage,
      subject: names.join(', '),
    ),
    _ => DebianFailed(InstallProblem.unexpected, details: '$error'),
  };

  // The selection itself stands for the device's tools; a Terminal takes
  // [selected] when it opens.
  @override
  RuntimeKind get kind => selected.kind;

  @override
  String get name => selected.name;

  @override
  String? get unavailable => selected.unavailable;

  @override
  Future<String> home() => selected.home();

  @override
  Future<TerminalSession> open(TerminalSize size) => selected.open(size);

  @override
  String? pathFor(String hostPath) => selected.pathFor(hostPath);

  @override
  String? hostPathFor(String path) => selected.hostPathFor(path);

  @override
  RuntimeRun run(String command, {required String folder}) =>
      selected.run(command, folder: folder);

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
    installer.close();
    graphics?.dispose();
    updates.dispose();
    super.dispose();
  }
}
