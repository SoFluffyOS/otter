import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/services.dart';

/// The Monitor page in Settings: when Otter opens on a monitor, and how the
/// phone's touchpad feels.
SettingsSection monitorSettingsSection(MonitorSettingsSource source) {
  const initial = MonitorSettings();
  void update(MonitorSettings Function(MonitorSettings s) change) =>
      unawaited(source.updateSettings(change(source.settings)));
  String speed(double value) => switch (value) {
    .5 => 'Slowest',
    .75 => 'Slow',
    1.0 => 'Normal',
    1.5 => 'Fast',
    _ => 'Fastest',
  };
  return SettingsSection(
    label: 'Monitor',
    icon: LucideIcons.monitor,
    listenable: source,
    items: () {
      final s = source.settings;
      return [
        SettingsItem(
          title: 'Open on an attached monitor',
          keywords: 'automatically display screen hdmi usb-c external',
          modified: s.autoOpen != initial.autoOpen,
          reset: () => update((s) => s.copyWith(autoOpen: initial.autoOpen)),
          builder: (_) => SettingsToggle(
            label: 'Open on an attached monitor',
            icon: LucideIcons.monitorUp,
            value: s.autoOpen,
            onChange: (v) => update((s) => s.copyWith(autoOpen: v)),
          ),
        ),
        SettingsItem(
          title: 'Touchpad speed',
          keywords:
              'pointer cursor mouse sensitivity '
              '${MonitorSettings.speeds.map(speed).join(' ')}',
          modified: s.speed != initial.speed,
          reset: () => update((s) => s.copyWith(speed: initial.speed)),
          builder: (_) => SettingsChoice<double>(
            title: 'Touchpad speed',
            values: MonitorSettings.speeds,
            label: speed,
            selected: s.speed,
            onSelect: (v) => update((s) => s.copyWith(speed: v)),
          ),
        ),
        SettingsItem(
          title: 'Natural scrolling',
          keywords: 'touchpad two fingers reverse direction content',
          modified: s.naturalScroll != initial.naturalScroll,
          reset: () =>
              update((s) => s.copyWith(naturalScroll: initial.naturalScroll)),
          builder: (_) => SettingsToggle(
            label: 'Natural scrolling',
            icon: LucideIcons.arrowDownUp,
            value: s.naturalScroll,
            onChange: (v) => update((s) => s.copyWith(naturalScroll: v)),
          ),
        ),
        SettingsItem(
          title: 'Tap to click',
          keywords: 'touchpad tap buttons click',
          modified: s.tapToClick != initial.tapToClick,
          reset: () =>
              update((s) => s.copyWith(tapToClick: initial.tapToClick)),
          builder: (_) => SettingsToggle(
            label: 'Tap to click',
            icon: LucideIcons.pointer,
            value: s.tapToClick,
            onChange: (v) => update((s) => s.copyWith(tapToClick: v)),
          ),
        ),
      ];
    },
  );
}
