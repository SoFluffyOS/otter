import 'package:otter/wiring/platform_files.dart';

/// Browsers give Otter no file system, so Files shows the bundled samples.
Future<PlatformFiles?> loadPlatformFiles() async => null;
