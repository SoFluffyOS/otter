import 'dart:io';

import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/process_run.dart';
import 'package:otter_runtime/services/pty_session.dart';
import 'package:otter_runtime/services/terminal_session.dart';

/// The device's own shell: `/system/bin/sh` with toybox on Android, `sh`
/// on Linux and macOS, `cmd` on Windows. Nothing is installed.
class NativeToolsRuntime implements LinuxRuntime {
  NativeToolsRuntime({
    required this.locateHome,
    ProcessStarter? start,
    PtyStarter? openTerminal,
    String? operatingSystem,
    Map<String, String>? environment,
  }) : _start = start ?? startProcess,
       _openTerminal = openTerminal ?? PtyTerminalSession.start,
       _system = operatingSystem ?? Platform.operatingSystem,
       _environment = environment ?? Platform.environment;

  /// Finds the folder commands start in.
  final Future<String> Function() locateHome;

  @override
  Future<String> home() => locateHome();
  final ProcessStarter _start;
  final PtyStarter _openTerminal;
  final String _system;
  final Map<String, String> _environment;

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

  /// The shell a Terminal opens: the person's own on Linux and macOS.
  String get terminalShell => switch (_system) {
    'windows' => 'cmd',
    'android' => '/system/bin/sh',
    _ => _environment['SHELL'] ?? '/bin/sh',
  };

  @override
  Future<TerminalSession> open(TerminalSize size) async {
    final folder = await home();
    return _openTerminal((
      executable: terminalShell,
      arguments: const [],
      folder: folder,
      environment: {
        // An Android app's own home is a folder it can't use.
        if (_system == 'android') 'HOME': folder,
      },
    ), size);
  }

  @override
  String? pathFor(String hostPath) => hostPath;

  @override
  String? hostPathFor(String path) => path;

  @override
  RuntimeRun run(String command, {required String folder}) {
    final (shell, arguments) = shellFor(command);
    return ProcessRun(
      _start(shell, arguments, workingDirectory: folder),
      windows: _system == 'windows',
    );
  }
}
