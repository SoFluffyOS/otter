import 'dart:io';

import 'package:flutter/services.dart';

/// What Windows needs to run here: where Android put the engine, the
/// folder for Otter's own data, and whether the device can run it at all.
typedef WindowsSetup = ({String libraries, String data, bool fit});

/// The engine from the APK, on phones with a 64-bit ARM processor, or null
/// where there is none.
Future<WindowsSetup?> locateWindows() async {
  if (!Platform.isAndroid) return null;
  try {
    final info = await const MethodChannel('dev.sofluffy.otter/linux')
        .invokeMapMethod<String, Object?>('setup');
    final libraries = info?['nativeLibraryDir'];
    final data = info?['data'];
    if (libraries is! String || data is! String) return null;
    // It's built for 64-bit ARM only, so elsewhere it isn't there.
    if (!File('$libraries/libpocketnt.so').existsSync()) return null;
    return (libraries: libraries, data: data, fit: await _smallPages());
  } on Exception {
    // No Windows rather than no Otter.
    return null;
  }
}

/// Whether memory comes in pages of 4 KB, which Windows' files count on.
Future<bool> _smallPages() async {
  final result = await Process.run('/system/bin/getconf', ['PAGESIZE']);
  final size = int.tryParse('${result.stdout}'.trim());
  // A phone without the tool is an old one, and those have small pages.
  return size == null || size == 4096;
}
