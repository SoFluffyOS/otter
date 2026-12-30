import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/services/windows_folders.dart';
import 'package:otter_windows_apps/services/windows_installer.dart';
import 'package:otter_windows_apps/services/windows_session.dart';

/// Microsoft's Visual C++ runtime: files that many programs need and a new
/// Windows doesn't have.
enum WindowsRuntime {
  /// For 64-bit programs, those for ARM included.
  wide(
    url:
        'https://download.visualstudio.microsoft.com/download/pr/'
        'ced55bd0-7b56-4221-832d-ba87f2f40e8c/'
        'CC0FF0EB1DC3F5188AE6300FAEF32BF5BEEBA4BDD6E8E445A9184072096B713B/'
        'VC_redist.x64.exe',
    size: 25635768,
    sha256: 'cc0ff0eb1dc3f5188ae6300faef32bf5beeba4bdd6e8e445a9184072096b713b',
  ),

  /// For 32-bit programs.
  narrow(
    url:
        'https://download.visualstudio.microsoft.com/download/pr/'
        'ced55bd0-7b56-4221-832d-ba87f2f40e8c/'
        '0C09F2611660441084CE0DF425C51C11E147E6447963C3690F97E0B25C55ED64/'
        'VC_redist.x86.exe',
    size: 13953392,
    sha256: '0c09f2611660441084ce0df425c51c11e147e6447963c3690f97e0b25c55ed64',
  );

  const WindowsRuntime({
    required this.url,
    required this.size,
    required this.sha256,
  });

  /// On Microsoft's own server.
  final String url;
  final int size;
  final String sha256;

  /// Whether [file] is part of the runtime.
  static bool has(String file) => _files.hasMatch(file.toLowerCase());

  static final _files = RegExp(
    r'^(vcruntime|msvcp|concrt|vccorlib|vcomp|vcamp|mfc|mfcm)140'
    r'[a-z0-9_]*\.dll$',
  );
}

/// How far installing the runtime is.
sealed class RuntimeStatus {
  const RuntimeStatus();
}

/// Nothing is being installed.
class RuntimeIdle extends RuntimeStatus {
  const RuntimeIdle();
}

/// [done] of [total] bytes are downloaded.
class RuntimeDownloading extends RuntimeStatus {
  const RuntimeDownloading(this.done, this.total);

  final int done, total;
}

/// Microsoft's installer runs in Windows.
class RuntimeInstalling extends RuntimeStatus {
  const RuntimeInstalling();
}

/// The last attempt went wrong.
class RuntimeFailed extends RuntimeStatus {
  const RuntimeFailed(this.failure);

  final WindowsInstallFailed failure;
}

/// Installs Microsoft's Visual C++ runtime in Windows, when the person asks
/// for it in the window of a program that lacks it.
class WindowsRuntimeInstall extends ChangeNotifier {
  WindowsRuntimeInstall(
    this.folders,
    this.session, {
    this.pause = const Duration(seconds: 3),
    this.look = const Duration(seconds: 1),
    this.patience = const Duration(minutes: 10),
    this.source = _source,
  });

  final WindowsFolders folders;
  final WindowsSession session;

  /// How long to wait before trying a broken connection again.
  final Duration pause;

  /// How often to look whether the installer is done, and for how long.
  final Duration look, patience;

  /// Where a runtime comes from.
  final ({String url, int size, String sha256}) Function(WindowsRuntime) source;

  static ({String url, int size, String sha256}) _source(
    WindowsRuntime runtime,
  ) => (url: runtime.url, size: runtime.size, sha256: runtime.sha256);

  RuntimeStatus get status => _status;
  RuntimeStatus _status = const RuntimeIdle();

  InstallCancel? _cancel;
  bool _disposed = false;

  /// The runtime a program lacks that can't find [file], one of its files.
  /// Windows keeps the 64-bit ones where a 32-bit program doesn't look.
  WindowsRuntime lacking(String file) =>
      File('${folders.root}/Windows/System32/${file.toLowerCase()}')
          .existsSync()
      ? WindowsRuntime.narrow
      : WindowsRuntime.wide;

  /// Downloads and installs [runtime]. Whether it's there now.
  Future<bool> install(WindowsRuntime runtime) async {
    if (_cancel != null) return false;
    final cancel = _cancel = InstallCancel();
    final from = source(runtime);
    _to(RuntimeDownloading(0, from.size));
    try {
      final file = await _download(runtime, from, cancel);
      _to(const RuntimeInstalling());
      await _run(file);
      _to(const RuntimeIdle());
      return true;
    } on InstallCancelled {
      _to(const RuntimeIdle());
    } on WindowsInstallFailed catch (failure) {
      _to(RuntimeFailed(failure));
    } on Object catch (error) {
      _to(
        RuntimeFailed(
          WindowsInstallFailed(WindowsProblem.unexpected, details: '$error'),
        ),
      );
    } finally {
      _cancel = null;
    }
    return false;
  }

  /// Stops the download. What came stays for the next time.
  void cancel() => _cancel?.cancel();

  Future<File> _download(
    WindowsRuntime runtime,
    ({String url, int size, String sha256}) from,
    InstallCancel cancel,
  ) async {
    final file = File('${folders.windows}/runtime-${runtime.name}.exe');
    final http = HttpSource(Uri.parse(from.url), pause: pause);
    try {
      await reachNetwork(
        () => http.download(
          from.url,
          file,
          size: from.size,
          cancel: cancel,
          progress: (bytes) {
            if (_status case RuntimeDownloading(:final done)
                when done ~/ 500000 != bytes ~/ 500000) {
              _to(RuntimeDownloading(bytes, from.size));
            }
          },
        ),
      );
    } on NetworkFailed catch (failure) {
      throw WindowsInstallFailed.network(failure);
    } finally {
      http.close();
    }
    if (await fileSha256(file.path, cancel: cancel) != from.sha256) {
      await file.delete();
      throw const WindowsInstallFailed(WindowsProblem.checksum);
    }
    return file;
  }

  /// Runs Microsoft's installer without its windows, from a batch file that
  /// writes down how it ended: the engine doesn't tell.
  Future<void> _run(File installer) async {
    final folder = Directory('${folders.root}/ProgramData/Otter/runtime');
    final result = File('${folder.path}/result.txt');
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    var opened = false;
    try {
      await installer.rename('${folder.path}/runtime.exe');
      await File('${folder.path}/install.cmd').writeAsString(
        '@echo off\r\n'
        '"%~dp0runtime.exe" /install /quiet /norestart\r\n'
        // The name last, or a 0 before it would be a stream's number.
        '>"%~dp0result.tmp" echo %errorlevel%\r\n'
        'ren "%~dp0result.tmp" result.txt\r\n',
      );
      opened = true;
      await session.open(
        'cmd.exe\t/c\tC:\\ProgramData\\Otter\\runtime\\install.cmd',
      );
      final since = Stopwatch()..start();
      while (!await result.exists()) {
        if (session.state == WindowsState.off || since.elapsed > patience) {
          throw const WindowsInstallFailed(WindowsProblem.runtime);
        }
        await Future<void>.delayed(look);
      }
      final code = int.tryParse((await result.readAsString()).trim());
      if (!_fine.contains(code)) {
        throw WindowsInstallFailed(WindowsProblem.runtime, details: '$code');
      }
    } finally {
      if (opened) session.release();
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        // The installer may still hold it. The next time deletes it.
      }
    }
  }

  /// Done, a newer one is there, and done once Windows starts again.
  static const _fine = {0, 1638, 3010};

  void _to(RuntimeStatus status) {
    _status = status;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
    super.dispose();
  }
}
