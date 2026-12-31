import 'package:flutter/widgets.dart';

/// A folder of the device that Debian can have, once the person says so.
class HostFolder {
  const HostFolder({
    required this.path,
    required this.name,
    required this.labelOf,
    required this.icon,
  });

  /// Where it is on the device.
  final String path;

  /// What it's called inside Debian, the same in every language.
  final String name;

  /// What the person reads, in the language on screen.
  final String Function() labelOf;
  final IconData icon;
}

/// The folders there are to choose from now.
class HostFolders {
  const HostFolders(this.folders, {this.allowAccess});

  static const none = HostFolders([]);

  final List<HostFolder> folders;

  /// Asks for access to the device's storage, where Otter has none yet and
  /// so knows of no more folders.
  final Future<void> Function()? allowAccess;
}
