import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_updates/otter_updates.dart';

/// Tells of a new version among the desktop's notifications, once: opened or
/// cleared, it doesn't come back for that version.
class UpdateNotice {
  UpdateNotice(this.updates, this.desktop) {
    updates.addListener(_changed);
    desktop.notifications.addListener(_cleared);
  }

  static const id = NotificationId('update');

  final UpdatesViewModel updates;
  final DesktopViewModel desktop;

  /// The version the notice is about, while it shows.
  OtterVersion? _shown;

  void _changed() {
    final version = updates.news?.version;
    if (version == _shown) return;
    _shown = version;
    if (version == null) {
      desktop.notifications.dismiss(id);
      return;
    }
    final l10n = updatesL10n();
    desktop.tell(
      id,
      title: l10n.updatesNoticeTitle('$version'),
      body: l10n.updatesNoticeBody,
      page: updatesPageId,
    );
  }

  void _cleared() {
    if (_shown == null || desktop.notifications.find(id) != null) return;
    _shown = null;
    updates.heard();
  }

  void dispose() {
    updates.removeListener(_changed);
    desktop.notifications.removeListener(_cleared);
  }
}
