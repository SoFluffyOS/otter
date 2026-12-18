import 'dart:io';

import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/process_run.dart';

/// The device's own shell: `/system/bin/sh` with toybox on Android, `sh`
/// on Linux and macOS, `cmd` on Windows. Nothing is installed.
class NativeToolsRuntime implements LinuxRuntime {
  NativeToolsRuntime({
    required this.locateHome,
    ProcessStarter? start,
    String? operatingSystem,
  }) : _start = start ?? startProcess,
       _system = operatingSystem ?? Platform.operatingSystem;

  /// Finds the folder commands start in.
  final Future<String> Function() locateHome;

  @override
  Future<String> home() => locateHome();
  final ProcessStarter _start;
  final String _system;

  @override
  RuntimeKind get kind => RuntimeKind.nativeTools;

  @override
  String get name => switch (_system) {
    'android' => runtimeL10n().terminalNativeAndroid,
    'windows' => runtimeL10n().terminalNativeWindows,
    _ => runtimeL10n().terminalNativeOther,
  };

  @override
  String? get unavailable => null;

  /// The shell and its arguments that run [command].
  (String, List<String>) shellFor(String command) => switch (_system) {
    'windows' => ('cmd', ['/c', command]),
    'android' => ('/system/bin/sh', ['-c', command]),
    _ => ('/bin/sh', ['-c', command]),
  };

  @override
  Future<String?> resolveFolder(String from, String path) async {
    final target = path.isEmpty
        ? Directory(await home())
        : Directory(path).isAbsolute
        ? Directory(path)
        : Directory('$from${Platform.pathSeparator}$path');
    try {
      if (!await target.exists()) return null;
      return await target.resolveSymbolicLinks();
    } on FileSystemException {
      return null;
    }
  }

  @override
  RuntimeRun run(String command, {required String folder}) {
    final (shell, arguments) = shellFor(command);
    return ProcessRun(
      _start(shell, arguments, workingDirectory: folder),
      windows: _system == 'windows',
    );
  }
}
