import 'dart:io';

import 'package:otter_runtime/services/debian/debian_installer.dart';
import 'package:otter_runtime/services/debian/install_types.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/native_tools_runtime.dart';
import 'package:otter_runtime/services/proot_binary.dart';
import 'package:otter_runtime/services/proot_runtime.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';

/// The device's own tools, starting in the folder [home] finds. With
/// [linux], Debian can be installed beside them, and the result is a
/// [RuntimeViewModel] that chooses between the two.
LinuxRuntime loadRuntime({
  required Future<String> Function() home,
  LinuxSetup? linux,
  RuntimePreferences? preferences,
}) {
  final native = NativeToolsRuntime(locateHome: home);
  if (linux == null) return native;
  final folders = LinuxFolders(linux.data);
  return RuntimeViewModel(
    native: native,
    debian: ProotRuntime(
      binary: linux.proot,
      root: folders.root,
      tmp: folders.tmp,
      fakeProc: folders.fakeProc,
      runtimeFolder: folders.run,
      sharedMemory: folders.sharedMemory,
    ),
    installer: DebianInstaller(
      folders: folders,
      architecture: linux.architecture,
      proot: linux.proot,
      nameservers: Platform.isAndroid ? null : _hostNameservers(),
    ),
    preferences: preferences,
  );
}

/// The name servers a computer itself uses, when it says.
List<String>? _hostNameservers() {
  try {
    final servers = [
      for (final line in File('/etc/resolv.conf').readAsLinesSync())
        if (line.trim().split(RegExp(r'\s+')) case ['nameserver', final ip]) ip,
    ];
    return servers.isEmpty ? null : servers;
  } on FileSystemException {
    return null;
  }
}
