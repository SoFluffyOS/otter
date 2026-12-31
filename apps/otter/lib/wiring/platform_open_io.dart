import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Opens [target], a file's path or a web page, with what the computer has
/// for it. False when that didn't work.
Future<bool> openOutside(String target) async {
  try {
    if (Platform.isWindows) return _shellOpen(target);
    final command = Platform.isMacOS ? 'open' : 'xdg-open';
    final result = await Process.run(command, [target]);
    return result.exitCode == 0;
  } catch (_) {
    return false;
  }
}

bool _shellOpen(String target) {
  final shell = DynamicLibrary.open('shell32.dll');
  final execute = shell
      .lookupFunction<
        IntPtr Function(
          IntPtr,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Int32,
        ),
        int Function(
          int,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          Pointer<Utf16>,
          int,
        )
      >('ShellExecuteW');
  final verb = 'open'.toNativeUtf16();
  final file = target.toNativeUtf16();
  try {
    // Values above 32 mean the shell found an app and started it.
    return execute(0, verb, file, nullptr, nullptr, 1) > 32;
  } finally {
    malloc.free(verb);
    malloc.free(file);
  }
}
