import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_desktop/l10n/l10n.dart';
import 'package:otter_desktop/services/backup_choice.dart';

/// The Backup page in Settings: whether Android may copy notes and settings
/// to the person's Google account.
SettingsSection backupSettingsSection(BackupChoice choice) {
  void turn({required bool on}) => unawaited(choice.turn(on: on));
  return _BackupSection(
    icon: LucideIcons.cloudUpload,
    listenable: choice,
    items: () {
      final l10n = otterDesktopL10n();
      return [
        SettingsItem(
          title: l10n.backupNotes,
          keywords: l10n.backupKeywords,
          modified: choice.on,
          reset: () => turn(on: false),
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SettingsToggle(
                label: context.otterDesktopL10n.backupNotes,
                icon: LucideIcons.cloudUpload,
                value: choice.on,
                onChange: (v) => turn(on: v),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Text(
                  context.otterDesktopL10n.backupDetail,
                  style: TextStyle(
                    fontWeight: FontWeight.w400,
                    color: context.palette.secondaryText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ];
    },
  );
}

/// A [SettingsSection] whose name is looked up each time Settings shows it.
class _BackupSection extends SettingsSection {
  const _BackupSection({
    required super.icon,
    required super.items,
    super.listenable,
  }) : super(label: '', id: 'backup');

  @override
  String get label => otterDesktopL10n().backupPage;
}
