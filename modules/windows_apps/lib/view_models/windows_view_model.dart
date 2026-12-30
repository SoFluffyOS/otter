import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/services/windows_image.dart';
import 'package:otter_windows_apps/services/windows_installer.dart';
import 'package:otter_windows_apps/services/windows_session.dart';

/// Where Windows stands on this device.
sealed class WindowsStatus {
  const WindowsStatus();
}

/// This device can't run Windows: its memory pages aren't 4 KB.
class WindowsUnfit extends WindowsStatus {
  const WindowsUnfit();
}

/// Not installed. [downloaded] bytes of the image are there from before.
class WindowsAbsent extends WindowsStatus {
  const WindowsAbsent([this.downloaded = 0]);

  final int downloaded;
}

class WindowsInstalling extends WindowsStatus {
  const WindowsInstalling(this.progress);

  final WindowsProgress progress;
}

class WindowsInstalled extends WindowsStatus {
  const WindowsInstalled(this.info);

  final WindowsInfo info;
}

class WindowsRemoving extends WindowsStatus {
  const WindowsRemoving();
}

/// The last attempt went wrong.
class WindowsFailed extends WindowsStatus {
  const WindowsFailed(this.failure);

  final WindowsInstallFailed failure;

  /// Removing failed, so some of Windows may still be there.
  bool get removing => failure.problem == WindowsProblem.remove;
}

/// Windows on this device: installing it, removing it and stopping it.
class WindowsViewModel extends ChangeNotifier {
  WindowsViewModel(this.installer, this.session, {bool fit = true})
    : _status = fit ? const WindowsAbsent() : const WindowsUnfit() {
    session.addListener(_changed);
  }

  final WindowsInstaller installer;
  final WindowsSession session;

  WindowsStatus get status => _status;
  WindowsStatus _status;

  InstallCancel? _cancel;
  bool _disposed = false;

  WindowsImage get image => installer.image;
  bool get installed => _status is WindowsInstalled;

  /// Whether Windows runs now, in the background or with windows.
  bool get running => session.state != WindowsState.off;

  /// Looks whether Windows is installed.
  Future<void> load() async {
    if (_status is! WindowsAbsent && _status is! WindowsInstalled) return;
    final status = await _now();
    // An install may have begun meanwhile.
    if (_status is! WindowsAbsent && _status is! WindowsInstalled) return;
    _to(status);
    if (installed) await session.programs?.load();
  }

  Future<WindowsStatus> _now() async {
    final info = await installer.installed();
    return info == null
        ? WindowsAbsent(await installer.downloaded())
        : WindowsInstalled(info);
  }

  /// Downloads and sets up Windows, going on where the last time stopped.
  Future<void> install() async {
    if (_status is! WindowsAbsent && _status is! WindowsFailed) return;
    final cancel = _cancel = InstallCancel();
    _to(
      WindowsInstalling((
        step: WindowsStep.download,
        done: 0,
        total: image.size,
      )),
    );
    WindowsStatus status;
    try {
      final info = await installer.install(
        cancel: cancel,
        onProgress: (progress) {
          if (_status case WindowsInstalling(progress: final last)
              when _differs(last, progress)) {
            _to(WindowsInstalling(progress));
          }
        },
      );
      status = WindowsInstalled(info);
    } on InstallCancelled {
      status = await _now();
    } on WindowsInstallFailed catch (failure) {
      status = WindowsFailed(failure);
    } on Object catch (error) {
      status = WindowsFailed(
        WindowsInstallFailed(WindowsProblem.unexpected, details: '$error'),
      );
    } finally {
      _cancel = null;
    }
    _to(status);
  }

  /// Whether the page would show [now] any other than [last]: bytes come
  /// far more often than it's worth drawing them.
  static bool _differs(WindowsProgress last, WindowsProgress now) =>
      last.step != now.step ||
      last.total != now.total ||
      last.done ~/ 5000000 != now.done ~/ 5000000;

  /// Stops installing. What was downloaded stays for the next time.
  void cancel() => _cancel?.cancel();

  /// Deletes what was downloaded.
  Future<void> discard() async {
    if (_status is! WindowsAbsent) return;
    await installer.discard();
    _to(await _now());
  }

  /// Ends Windows and deletes it with everything in it.
  Future<void> remove() async {
    if (_status is! WindowsInstalled && _status is! WindowsFailed) return;
    _to(const WindowsRemoving());
    WindowsStatus status;
    try {
      await session.stop();
      await installer.remove();
      await session.programs?.load();
      status = const WindowsAbsent();
    } on Object catch (error) {
      status = WindowsFailed(
        WindowsInstallFailed(WindowsProblem.remove, details: '$error'),
      );
    }
    _to(status);
  }

  /// Puts a failed install behind.
  Future<void> dismiss() async {
    if (_status is! WindowsFailed) return;
    _to(await _now());
  }

  void _to(WindowsStatus status) {
    _status = status;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
    session.removeListener(_changed);
    super.dispose();
  }
}
