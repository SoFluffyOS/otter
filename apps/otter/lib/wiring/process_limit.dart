import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_runtime/otter_runtime.dart';

/// Android's limit on the processes Otter starts.
ProcessLimit androidProcessLimit() {
  const channel = MethodChannel('dev.sofluffy.otter/processes');
  return ProcessLimit(
    read: () async {
      try {
        return await channel.invokeMethod<bool>('limited') ?? false;
      } on PlatformException {
        return false;
      }
    },
    count: countProcesses,
    openOptions: () => channel.invokeMethod<void>('openOptions'),
  );
}

/// How many processes run beside this one. Android shows an app only its
/// own in [folder].
Future<int> countProcesses([String folder = '/proc']) async {
  var count = 0;
  try {
    await for (final entry in Directory(folder).list()) {
      final name = entry.path.split(Platform.pathSeparator).last;
      if (int.tryParse(name) != null) count += 1;
    }
  } on FileSystemException {
    // No telling.
  }
  return count > 0 ? count - 1 : 0;
}

/// Tells, among the desktop's notifications, that Android may close programs
/// or that it did: each once for as long as Otter runs.
class LimitNotice {
  LimitNotice(this.limit, this.desktop) {
    limit.addListener(_changed);
    desktop.onShellEnded = _shellEnded;
    limit.start();
  }

  static const nearId = NotificationId('process-limit');
  static const killedId = NotificationId('process-limit-killed');

  final ProcessLimit limit;
  final DesktopViewModel desktop;
  bool _toldNear = false, _toldKilled = false;

  /// A Terminal says 128 and the signal, as shells do.
  void _shellEnded(int code) {
    if (code == 128 + 9) limit.ended(-9);
  }

  void _changed() {
    final l10n = runtimeL10n();
    if (limit.killed && !_toldKilled) {
      // It says what the other would.
      _toldKilled = _toldNear = true;
      desktop
        ..notifications.remove(nearId)
        ..tell(
          killedId,
          title: l10n.linuxLimitKilledTitle,
          body: l10n.linuxLimitKilledBody,
          page: linuxPageId,
        );
    } else if (limit.near && !_toldNear) {
      _toldNear = true;
      desktop.tell(
        nearId,
        title: l10n.linuxLimitNearTitle,
        body: l10n.linuxLimitNearBody,
        page: linuxPageId,
      );
    } else if (!limit.on) {
      desktop.notifications
        ..remove(nearId)
        ..remove(killedId);
    }
  }

  void dispose() {
    limit.removeListener(_changed);
    desktop.onShellEnded = null;
  }
}
