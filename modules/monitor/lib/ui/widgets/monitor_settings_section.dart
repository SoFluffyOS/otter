import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_monitor/l10n/generated/monitor_localizations.dart';
import 'package:otter_monitor/l10n/l10n.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

/// The Monitor page in Settings: when Otter opens on a monitor, and how the
/// phone's touchpad feels. Its name and settings follow the language on
/// screen.
SettingsSection monitorSettingsSection(MonitorSettingsSource source) {
  const initial = MonitorSettings();
  void update(MonitorSettings Function(MonitorSettings s) change) =>
      unawaited(source.updateSettings(change(source.settings)));
  String speed(MonitorLocalizations l10n, double value) => switch (value) {
    .5 => l10n.touchpadSpeedSlowest,
    .75 => l10n.touchpadSpeedSlow,
    1.0 => l10n.touchpadSpeedNormal,
    1.5 => l10n.touchpadSpeedFast,
    _ => l10n.touchpadSpeedFastest,
  };
  return _MonitorSection(
    icon: LucideIcons.monitor,
    listenable: source,
    items: () {
      final s = source.settings;
      final l10n = monitorL10n();
      return [
        SettingsItem(
          title: l10n.monitorAutoOpen,
          keywords: l10n.monitorAutoOpenKeywords,
          modified: s.autoOpen != initial.autoOpen,
          reset: () => update((s) => s.copyWith(autoOpen: initial.autoOpen)),
          builder: (context) => SettingsToggle(
            label: context.monitorL10n.monitorAutoOpen,
            icon: LucideIcons.monitorUp,
            value: s.autoOpen,
            onChange: (v) => update((s) => s.copyWith(autoOpen: v)),
          ),
        ),
        SettingsItem(
          title: l10n.monitorOwnWallpaper,
          keywords: l10n.monitorOwnWallpaperKeywords,
          modified: s.ownWallpaper != initial.ownWallpaper,
          reset: () =>
              update((s) => s.copyWith(ownWallpaper: initial.ownWallpaper)),
          builder: (context) => SettingsToggle(
            label: context.monitorL10n.monitorOwnWallpaper,
            icon: LucideIcons.wallpaper,
            value: s.ownWallpaper,
            onChange: (v) => update((s) => s.copyWith(ownWallpaper: v)),
          ),
        ),
        SettingsItem(
          title: l10n.touchpadSpeed,
          keywords:
              '${l10n.touchpadSpeedKeywords} '
              '${MonitorSettings.speeds.map((v) => speed(l10n, v)).join(' ')}',
          modified: s.speed != initial.speed,
          reset: () => update((s) => s.copyWith(speed: initial.speed)),
          builder: (context) => SettingsChoice<double>(
            title: context.monitorL10n.touchpadSpeed,
            values: MonitorSettings.speeds,
            label: (v) => speed(context.monitorL10n, v),
            selected: s.speed,
            onSelect: (v) => update((s) => s.copyWith(speed: v)),
          ),
        ),
        SettingsItem(
          title: l10n.touchpadNaturalScroll,
          keywords: l10n.touchpadNaturalScrollKeywords,
          modified: s.naturalScroll != initial.naturalScroll,
          reset: () =>
              update((s) => s.copyWith(naturalScroll: initial.naturalScroll)),
          builder: (context) => SettingsToggle(
            label: context.monitorL10n.touchpadNaturalScroll,
            icon: LucideIcons.arrowDownUp,
            value: s.naturalScroll,
            onChange: (v) => update((s) => s.copyWith(naturalScroll: v)),
          ),
        ),
        SettingsItem(
          title: l10n.touchpadTapToClick,
          keywords: l10n.touchpadTapToClickKeywords,
          modified: s.tapToClick != initial.tapToClick,
          reset: () =>
              update((s) => s.copyWith(tapToClick: initial.tapToClick)),
          builder: (context) => SettingsToggle(
            label: context.monitorL10n.touchpadTapToClick,
            icon: LucideIcons.pointer,
            value: s.tapToClick,
            onChange: (v) => update((s) => s.copyWith(tapToClick: v)),
          ),
        ),
        SettingsItem(
          title: l10n.touchpadDarken,
          keywords: l10n.touchpadDarkenKeywords,
          modified: s.darken != initial.darken,
          reset: () => update((s) => s.copyWith(darken: initial.darken)),
          builder: (context) => SettingsToggle(
            label: context.monitorL10n.touchpadDarken,
            icon: LucideIcons.moon,
            value: s.darken,
            onChange: (v) => update((s) => s.copyWith(darken: v)),
          ),
        ),
      ];
    },
  );
}

/// A [SettingsSection] whose name is looked up each time Settings shows it.
class _MonitorSection extends SettingsSection {
  const _MonitorSection({
    required super.icon,
    required super.items,
    super.listenable,
  }) : super(label: '', id: 'monitor');

  @override
  String get label => monitorL10n().monitorSection;
}
