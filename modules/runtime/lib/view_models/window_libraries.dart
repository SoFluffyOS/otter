import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
// Not proot_runtime.dart: it opens terminals through dart:ffi, which a
// browser build doesn't have.
import 'package:otter_runtime/services/debian_folders.dart';
import 'package:otter_runtime/services/linux_runtime.dart';

/// Where the libraries for programs with windows stand.
enum WindowLibrariesState { missing, installing, installed, failed }

/// The libraries most Linux programs with windows need, installed with apt
/// in Debian: GTK 3 and 4, drawing without a GPU, icons, a font, Xwayland
/// for programs that only speak X11, and PulseAudio for sound.
class WindowLibraries extends ChangeNotifier {
  WindowLibraries({required this.debian, required this.root});

  /// Debian, to run apt in.
  final LinuxRuntime debian;

  /// The Linux root folder on the device, to see what dpkg installed.
  final String root;

  /// What is installed, without the packages each one brings along.
  static const packages = [
    'libgtk-3-0t64',
    'libgtk-4-1',
    'libegl1',
    'libgl1-mesa-dri',
    'librsvg2-common',
    'adwaita-icon-theme',
    'hicolor-icon-theme',
    'fonts-dejavu-core',
    'gsettings-desktop-schemas',
    'xwayland',
    'pulseaudio',
  ];

  /// What installs them: the package lists first, as an old list may name
  /// files the mirror no longer has.
  static final command =
      'export DEBIAN_FRONTEND=noninteractive; apt-get update && '
      'apt-get install -y --no-install-recommends ${packages.join(' ')}';

  WindowLibrariesState get state => _state;
  WindowLibrariesState _state = WindowLibrariesState.missing;

  /// What apt printed last, while it installs.
  String get activity => _activity;
  String _activity = '';

  /// The last lines apt printed, when installing failed.
  String get details => _details;
  String _details = '';

  RuntimeRun? _run;
  bool _cancelled = false;
  bool _disposed = false;

  /// Looks at what dpkg installed.
  void check() {
    if (_state == WindowLibrariesState.installing) return;
    _state = _installed()
        ? WindowLibrariesState.installed
        : WindowLibrariesState.missing;
    _changed();
  }

  bool _installed() {
    final Set<String> listed;
    try {
      listed = {
        for (final file in Directory(
          '$root/var/lib/dpkg/info',
        ).listSync(followLinks: false))
          file.uri.pathSegments.last,
      };
    } on FileSystemException {
      return false;
    }
    // A package for one architecture is listed as name:arch.list.
    return packages.every(
      (package) =>
          listed.contains('$package.list') ||
          listed.any(
            (name) => name.startsWith('$package:') && name.endsWith('.list'),
          ),
    );
  }

  /// Installs the libraries with apt.
  Future<void> install() async {
    if (_state == WindowLibrariesState.installing) return;
    _state = WindowLibrariesState.installing;
    _activity = '';
    _details = '';
    _cancelled = false;
    _changed();
    final tail = <String>[];
    final run = _run = debian.run(command, folder: debianHome);
    await for (final line in run.output) {
      if (line.partial || line.text.trim().isEmpty) continue;
      tail.add(line.text);
      if (tail.length > 8) tail.removeAt(0);
      _activity = line.text.trim();
      _changed();
    }
    final code = await run.exitCode;
    _run = null;
    if (_disposed) return;
    _activity = '';
    if (code == 0 && _installed()) {
      _state = WindowLibrariesState.installed;
    } else if (_cancelled) {
      _state = _installed()
          ? WindowLibrariesState.installed
          : WindowLibrariesState.missing;
    } else {
      _state = WindowLibrariesState.failed;
      _details = tail.join('\n');
    }
    _changed();
  }

  /// Stops installing.
  void cancel() {
    if (_run case final run?) {
      _cancelled = true;
      run.stop();
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _run?.stop();
    super.dispose();
  }
}
