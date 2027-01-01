import 'dart:async';

import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/terminal_session.dart';

/// Where nothing can run commands, such as in a browser.
class UnavailableRuntime implements LinuxRuntime {
  const UnavailableRuntime();

  @override
  RuntimeKind get kind => RuntimeKind.unavailable;

  @override
  String get name => runtimeL10n().terminalNoRuntime;

  @override
  String? get unavailable => runtimeL10n().terminalUnavailableBrowser;

  @override
  Future<String> home() async => '';

  @override
  Future<TerminalSession> open(TerminalSize size) =>
      throw UnsupportedError('No runtime here');

  @override
  String? pathFor(String hostPath) => null;

  @override
  String? hostPathFor(String path) => null;

  @override
  RuntimeRun run(String command, {required String folder}) =>
      throw UnsupportedError('No runtime here');
}
