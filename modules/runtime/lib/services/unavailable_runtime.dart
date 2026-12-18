import 'dart:async';

import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/linux_runtime.dart';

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
  Future<String?> resolveFolder(String from, String path) async => null;

  @override
  RuntimeRun run(String command, {required String folder}) =>
      throw UnsupportedError('No runtime here');
}
