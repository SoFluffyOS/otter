import 'dart:async';

import 'package:otter_runtime/services/linux_runtime.dart';

/// Where nothing can run commands, such as in a browser.
class UnavailableRuntime implements LinuxRuntime {
  const UnavailableRuntime();

  @override
  RuntimeKind get kind => RuntimeKind.unavailable;

  @override
  String get name => 'nothing';

  @override
  String? get unavailable =>
      'The terminal needs Otter on a phone or computer. A browser can\'t run commands.';

  @override
  Future<String> home() async => '';

  @override
  Future<String?> resolveFolder(String from, String path) async => null;

  @override
  RuntimeRun run(String command, {required String folder}) =>
      throw UnsupportedError('No runtime here');
}
