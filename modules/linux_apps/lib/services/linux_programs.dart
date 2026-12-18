import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:otter_linux_apps/services/desktop_entries.dart';

/// Starts [command] in Linux with `/bin/sh -c`, and completes with its
/// exit code when it ends.
typedef StartProgram = Future<int> Function(String command);

/// The programs Debian lists to start, read again when an install or
/// removal changes them.
class LinuxPrograms extends ChangeNotifier {
  LinuxPrograms(this.root, {required this.start, List<DesktopEntry>? entries})
    : _entries = entries ?? const [];

  /// The Linux root folder on the device.
  final String root;

  /// Starts a program's command.
  final StartProgram start;

  /// The programs, sorted by name.
  List<DesktopEntry> get entries => _entries;
  List<DesktopEntry> _entries;

  final _watches = <StreamSubscription<FileSystemEvent>>[];
  Timer? _settle;
  bool _disposed = false;

  /// How long changes have to stop before the programs are read again:
  /// an install writes many files.
  static const settle = Duration(seconds: 1);

  /// Reads the programs again, away from the screen's thread.
  Future<void> load() async {
    final root = this.root;
    final List<DesktopEntry> entries;
    try {
      entries = await Isolate.run(() => readDesktopEntries(root));
    } on Object catch (error) {
      debugPrint('linux programs: not read: $error');
      return;
    }
    if (_disposed) return;
    _entries = entries;
    notifyListeners();
  }

  /// Reads the programs now, and again whenever their folders change.
  void watch() {
    unawaited(load());
    _watchFolders();
  }

  void _watchFolders() {
    for (final watch in _watches) {
      unawaited(watch.cancel());
    }
    _watches.clear();
    for (final (folder, parent) in const [
      ('/usr/share/applications', '/usr/share'),
      ('/root/.local/share/applications', '/root/.local/share'),
    ]) {
      final applications = Directory('$root$folder');
      final events = applications.existsSync()
          ? applications.watch(recursive: true)
          // Until a program with a window is installed, the folder may
          // not exist: wait for it to appear.
          : Directory('$root$parent').existsSync()
          ? Directory('$root$parent').watch()
          : null;
      if (events == null) continue;
      _watches.add(
        events.listen(
          (event) {
            if (!applications.existsSync() &&
                !event.path.endsWith('applications')) {
              return;
            }
            _settle?.cancel();
            _settle = Timer(settle, () {
              if (_disposed) return;
              _watchFolders();
              unawaited(load());
            });
          },
          // A folder that can't be watched is read again only on demand.
          onError: (Object _) {},
        ),
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _settle?.cancel();
    for (final watch in _watches) {
      unawaited(watch.cancel());
    }
    super.dispose();
  }
}
