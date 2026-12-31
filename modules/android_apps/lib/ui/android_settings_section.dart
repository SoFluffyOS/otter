import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_android_apps/l10n/l10n.dart';
import 'package:otter_android_apps/services/android_link.dart';
import 'package:otter_install/otter_install.dart';

/// The Android apps page in Settings: whether the helper runs, and how to
/// start it.
SettingsSection androidSettingsSection(AndroidLink link) => _AndroidSection(
  icon: LucideIcons.smartphone,
  listenable: link,
  items: () {
    final l10n = androidAppsL10n();
    return [
      SettingsItem(
        title: l10n.androidWindows,
        keywords: l10n.androidWindowsKeywords,
        builder: (context) => SettingsField(
          title: context.androidAppsL10n.androidWindows,
          child: _StatusView(link: link),
        ),
      ),
    ];
  },
);

class _AndroidSection extends SettingsSection {
  const _AndroidSection({
    required super.icon,
    required super.items,
    super.listenable,
  }) : super(label: '', id: 'android');

  /// Looked up each time it shows, so it follows the language.
  @override
  String get label => androidAppsL10n().androidPage;
}

class _StatusView extends StatelessWidget {
  const _StatusView({required this.link});

  final AndroidLink link;

  @override
  Widget build(BuildContext context) {
    final l10n = context.androidAppsL10n;
    if (!link.supported) return InstallNote(l10n.androidUnsupported);
    if (link.connected) return InstallNote(l10n.androidOn);
    final (text, start) = switch (link.shizuku) {
      Shizuku.missing => (l10n.androidOff, null),
      Shizuku.stopped => (l10n.androidStopped, l10n.androidOpenShizuku),
      Shizuku.running => (l10n.androidAsk, l10n.androidUseShizuku),
      Shizuku.refused => (l10n.androidRefused, l10n.androidOpenShizuku),
      Shizuku.allowed => (l10n.androidReady, l10n.androidStart),
    };
    return InstallPanel(
      text: text,
      // Only its own text says what to do with it.
      detail: start == null ? link.command : '',
      actions: [
        if (start != null)
          installAction(start, link.startWithShizuku, primary: true),
        installAction(
          l10n.androidCopy,
          () => unawaited(Clipboard.setData(ClipboardData(text: link.command))),
          primary: start == null,
        ),
      ],
    );
  }
}
