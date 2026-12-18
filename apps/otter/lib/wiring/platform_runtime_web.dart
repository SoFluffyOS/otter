import 'package:otter_runtime/otter_runtime.dart';

/// A browser has no folders for a terminal.
Future<String> otterHome() async => '';

/// A browser runs no Linux.
Future<LinuxSetup?> locateLinux() async => null;
