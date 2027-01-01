/// Linux programs with windows, shown as Otter windows.
library;

export 'l10n/l10n.dart' show LinuxAppsL10nContext, linuxAppsL10nDelegates;
export 'services/compositor.dart';
export 'services/desktop_entries.dart' show DesktopEntry, readDesktopEntries;
export 'services/file_types.dart' show FileTypes;
export 'services/linux_appearance.dart';
export 'services/linux_apps.dart';
export 'services/linux_chromium.dart';
export 'services/linux_links.dart';
export 'services/linux_media.dart';
export 'services/linux_notifications.dart';
export 'services/linux_programs.dart';
export 'services/linux_screen_saver.dart';
export 'services/linux_title_bars.dart';
export 'services/linux_vlc.dart';
export 'services/session_bus.dart';
export 'services/sound_host.dart';
export 'services/wayland_host.dart';
export 'services/xwayland_host.dart';
export 'ui/linux_window_view.dart';
export 'ui/program_icon.dart';
export 'ui/program_start_view.dart';
