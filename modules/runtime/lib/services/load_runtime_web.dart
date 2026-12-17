import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/unavailable_runtime.dart';

/// A browser runs no commands.
LinuxRuntime loadRuntime({required Future<String> Function() home}) =>
    const UnavailableRuntime();
