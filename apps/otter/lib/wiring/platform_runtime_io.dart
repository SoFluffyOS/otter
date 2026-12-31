import 'dart:io';

import 'package:flutter/services.dart';
import 'package:otter_runtime/otter_runtime.dart';
import 'package:otter_runtime/services/debian/debian_installer.dart';
import 'package:path_provider/path_provider.dart';

/// Where the Terminal starts: Otter's own folder on a phone, the person's
/// home folder on a computer.
Future<String> otterHome() async {
  if (Platform.isAndroid || Platform.isIOS) {
    return (await getApplicationSupportDirectory()).path;
  }
  return Platform.environment['HOME'] ??
      Platform.environment['USERPROFILE'] ??
      Directory.current.path;
}

/// What Debian needs here, or null where it can't run: PRoot from the APK
/// on Android, a `proot` on the PATH on Linux, nothing elsewhere.
Future<LinuxSetup?> locateLinux() async {
  try {
    if (Platform.isAndroid) return await _androidSetup();
    if (Platform.isLinux) return await _linuxSetup();
  } on Exception {
    // No Linux rather than no Otter.
  }
  return null;
}

Future<LinuxSetup?> _androidSetup() async {
  final info = await const MethodChannel('dev.sofluffy.otter/linux')
      .invokeMapMethod<String, Object?>('setup');
  final libraries = info?['nativeLibraryDir'];
  final abis = info?['abis'];
  final data = info?['data'];
  if (libraries is! String || abis is! List || data is! String) return null;
  final proot = '$libraries/libproot.so';
  final architecture = abis
      .whereType<String>()
      .map(debianArchitecture)
      .nonNulls
      .firstOrNull;
  if (architecture == null || !File(proot).existsSync()) return null;
  String? beside(String name) {
    final path = '$libraries/$name';
    return File(path).existsSync() ? path : null;
  }

  return (
    proot: ProotBinary(
      proot,
      loader: beside('libproot-loader.so'),
      loader32: beside('libproot-loader32.so'),
      // Android keeps /proc/stat, /proc/uptime and others from apps.
      fakeProc: true,
    ),
    architecture: architecture,
    data: data,
    graphics: beside('libvirgl.so'),
  );
}

Future<LinuxSetup?> _linuxSetup() async {
  final which = await Process.run('which', ['proot']);
  if (which.exitCode != 0) return null;
  final machine = await Process.run('uname', ['-m']);
  final architecture = debianArchitecture('${machine.stdout}'.trim());
  if (architecture == null) return null;
  return (
    // The distributions' PRoot crashes guests with its seccomp shortcut on
    // recent kernels, and its link2symlink is unreliable; a desktop's
    // storage takes hard links anyway.
    proot: ProotBinary(
      '${which.stdout}'.trim(),
      extra: const {'PROOT_NO_SECCOMP': '1'},
      linkToSymlink: false,
    ),
    architecture: architecture,
    data: (await getApplicationSupportDirectory()).path,
    // A computer's own drivers work in Debian, or don't.
    graphics: null,
  );
}
