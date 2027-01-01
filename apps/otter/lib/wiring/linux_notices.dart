import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';

/// Shows what Linux programs tell the person among the desktop's
/// notifications, and tells the programs what becomes of it.
class LinuxNotices {
  LinuxNotices(this.linux, this.programs, this.desktop) {
    linux
      ..onShow = _show
      ..onGone = _gone;
    desktop
      ..onNotification = _used
      ..onNotificationReply = _reply
      ..notifications.addListener(_changed);
  }

  final LinuxNotifications linux;
  final LinuxApps programs;
  final DesktopViewModel desktop;

  /// Those in the panel, by the id they have there.
  final _shown = <NotificationId, int>{};

  static NotificationId _idOf(int id) => NotificationId('linux-$id');

  void _show(LinuxNotice notice) {
    final id = _idOf(notice.id);
    final app = programs.appNamed(entry: notice.entry, name: notice.program);
    _shown[id] = notice.id;
    desktop.notifications.post(
      DesktopNotification(
        id: id,
        app: app ?? AppId('linux-notices:${notice.program}'),
        appName: notice.program.isEmpty ? 'Linux' : notice.program,
        time: DateTime.now(),
        lines: [(title: notice.title, body: notice.body)],
        actions: [
          for (final (action, label) in notice.actions)
            NotificationAction(action, label),
        ],
        replyHint: notice.reply,
        progress: switch (notice.progress) {
          final progress? => NotificationProgress(current: progress, max: 100),
          null => null,
        },
      ),
    );
  }

  void _gone(int id) {
    final shown = _idOf(id);
    _shown.remove(shown);
    desktop.notifications.remove(shown);
  }

  /// The person opened a notification, or pressed its button [action].
  void _used(DesktopNotification item, String? action) {
    final id = _shown[item.id];
    if (id == null) return;
    if (action == null) return linux.opened(id);
    linux.act(id, action);
    // It did what it was for.
    desktop.notifications.remove(item.id);
  }

  Future<void> _reply(DesktopNotification item, String text) async {
    final id = _shown[item.id];
    if (id == null) return;
    await linux.reply(id, text);
    desktop.notifications.remove(item.id);
  }

  /// One that isn't there any more was dismissed.
  void _changed() {
    final notifications = desktop.notifications;
    for (final MapEntry(key: shown, value: id) in _shown.entries.toList()) {
      if (notifications.find(shown) != null) continue;
      _shown.remove(shown);
      linux.dismissed(id);
    }
  }

  void dispose() {
    linux
      ..onShow = null
      ..onGone = null;
    desktop
      ..onNotification = null
      ..onNotificationReply = null
      ..notifications.removeListener(_changed);
  }
}
