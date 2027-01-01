import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter_install/otter_install.dart';

/// What Files is copying, moving, packing or unpacking, once that takes long
/// enough for somebody to go and do something else.
class FileWork extends ChangeNotifier {
  FileWork(this.workspace) {
    workspace.addListener(_look);
  }

  /// Most work is over sooner and needs no notification.
  static const _long = Duration(seconds: 3);

  final FileWorkspace workspace;
  List<FileOperation> _running = const [];
  Timer? _wait;
  bool _shows = false;

  /// What it does now, or null when there is nothing worth telling.
  InstallNotice? get notice => _notice;
  InstallNotice? _notice;

  void _look() {
    for (final operation in _running) {
      operation.removeListener(_look);
    }
    _running = [
      for (final operation in workspace.operations)
        if (operation.running) operation,
    ];
    for (final operation in _running) {
      operation.addListener(_look);
    }
    if (_running.isEmpty) {
      _wait?.cancel();
      _wait = null;
      _shows = false;
    } else if (!_shows) {
      _wait ??= Timer(_long, leaving);
    }
    _tell();
  }

  /// Otter goes to the background: from there Android lets nothing begin that
  /// keeps it running, so this can't wait.
  void leaving() {
    if (_running.isEmpty) return;
    _shows = true;
    _tell();
  }

  void _tell() {
    final work = _shows ? _running.firstOrNull : null;
    final now = work == null
        ? null
        : (title: work.title, progress: work.fraction);
    if (now == _notice) return;
    _notice = now;
    notifyListeners();
  }

  @override
  void dispose() {
    workspace.removeListener(_look);
    for (final operation in _running) {
      operation.removeListener(_look);
    }
    _wait?.cancel();
    super.dispose();
  }
}
