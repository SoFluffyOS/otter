import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/l10n/l10n.dart';
import 'package:otter_windows_apps/services/windows_image.dart';
import 'package:otter_windows_apps/services/windows_installer.dart';
import 'package:otter_windows_apps/view_models/windows_view_model.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// The Windows page in Settings: installing, stopping and removing it.
/// Windows is a name, the same in every language.
SettingsSection windowsSettingsSection(WindowsViewModel model) =>
    SettingsSection(
      label: 'Windows',
      id: 'windows',
      icon: LucideIcons.grid2x2,
      listenable: model,
      items: () {
        final l10n = windowsAppsL10n();
        return [
          SettingsItem(
            title: l10n.windowsPrograms,
            keywords: l10n.windowsProgramsKeywords,
            builder: (context) => SettingsField(
              title: context.windowsAppsL10n.windowsPrograms,
              child: _StatusView(model: model),
            ),
          ),
          SettingsItem(
            title: l10n.windowsAbout,
            keywords: l10n.windowsAboutKeywords,
            builder: (context) => SettingsField(
              title: context.windowsAppsL10n.windowsAbout,
              child: InstallNote(
                context.windowsAppsL10n.windowsAboutBody(
                  model.image.host,
                  WindowsImage.terms,
                ),
              ),
            ),
          ),
        ];
      },
    );

class _StatusView extends StatelessWidget {
  const _StatusView({required this.model});

  final WindowsViewModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.windowsAppsL10n;
    String size(int bytes) => windowsSize(l10n, bytes);
    return switch (model.status) {
      WindowsUnfit() => InstallNote(l10n.windowsUnfit),
      WindowsAbsent(downloaded: 0) => InstallPanel(
        text: l10n.windowsIntro(
          size(model.image.download),
          size(WindowsDownloadInstaller.spaceFor(model.image)),
          size(model.image.unpacked),
          WindowsImage.terms,
        ),
        actions: [
          installAction(l10n.windowsInstall, model.install, primary: true),
        ],
      ),
      WindowsAbsent(:final downloaded) => InstallPanel(
        text: l10n.windowsPaused(size(downloaded), size(model.image.download)),
        actions: [
          installAction(l10n.windowsGoOn, model.install, primary: true),
          installAction(l10n.windowsDiscard, model.discard),
        ],
      ),
      WindowsInstalling(:final progress) => InstallPanel(
        text: switch (progress.step) {
          WindowsStep.download => l10n.windowsDownloading,
          WindowsStep.check => l10n.windowsChecking,
          WindowsStep.unpack => l10n.windowsUnpacking,
        },
        detail: progress.total == null
            ? ''
            : l10n.windowsAmount(size(progress.done), size(progress.total!)),
        progress: _fraction(progress),
        actions: [installAction(l10n.windowsPause, model.cancel)],
      ),
      WindowsInstalled(:final info) => InstallPanel(
        text: model.running
            ? l10n.windowsRunning
            : l10n.windowsInstalled(
                info.build,
                DateFormat.yMMMd(l10n.localeName)
                    .format(info.installedAt.toLocal()),
              ),
        actions: [
          if (model.running)
            installAction(l10n.windowsStop, model.session.stop),
          installAction(
            l10n.windowsRemove,
            () => _confirmRemove(context, model),
            destructive: true,
          ),
        ],
      ),
      WindowsRemoving() => InstallPanel(
        text: l10n.windowsRemoving,
        progress: null,
      ),
      WindowsFailed(:final failure, :final removing) => InstallPanel(
        text: windowsProblem(l10n, failure),
        error: true,
        detail: failure.details,
        actions: [
          installAction(
            l10n.windowsTryAgain,
            removing ? model.remove : model.install,
            primary: true,
          ),
          if (!removing) installAction(l10n.windowsDismiss, model.dismiss),
        ],
      ),
    };
  }
}

/// How far installing Windows is, for the notification while the person is
/// in another app, or null when nothing is being installed.
InstallNotice? windowsNotice(WindowsViewModel model) => switch (model.status) {
  WindowsInstalling(:final progress) => (
    title: windowsAppsL10n().windowsNotice,
    progress: _fraction(progress),
  ),
  _ => null,
};

double? _fraction(WindowsProgress progress) => switch (progress.total) {
  null || 0 => null,
  final total => (progress.done / total).clamp(0, 1),
};

/// What went wrong, in the language on screen.
String windowsProblem(
  WindowsAppsLocalizations l10n,
  WindowsInstallFailed failure,
) => switch (failure.problem) {
  WindowsProblem.unreachable => l10n.windowsProblemUnreachable,
  WindowsProblem.timeout => l10n.windowsProblemTimeout,
  WindowsProblem.serverError => l10n.windowsProblemServer,
  WindowsProblem.space => l10n.windowsProblemSpace(
    windowsSize(l10n, failure.needed),
    windowsSize(l10n, failure.free),
  ),
  WindowsProblem.checksum => l10n.windowsProblemChecksum,
  WindowsProblem.unpack => l10n.windowsProblemUnpack,
  WindowsProblem.remove => l10n.windowsProblemRemove,
  WindowsProblem.runtime => l10n.windowsProblemRuntime,
  WindowsProblem.unexpected => l10n.windowsProblemUnexpected,
};

/// [bytes] in gigabytes, as the language on screen writes them.
String windowsSize(WindowsAppsLocalizations l10n, int bytes) =>
    l10n.windowsGigabytes(
      NumberFormat.decimalPatternDigits(
        locale: l10n.localeName,
        decimalDigits: 1,
      ).format(bytes / 1e9),
    );

/// [bytes] in megabytes, as the language on screen writes them.
String windowsMegabytes(WindowsAppsLocalizations l10n, int bytes) =>
    l10n.windowsMegabytes(
      NumberFormat.decimalPattern(l10n.localeName)
          .format((bytes / 1e6).round()),
    );

Future<void> _confirmRemove(
  BuildContext context,
  WindowsViewModel model,
) async {
  final ok = await DialogCard.show<bool>(
    context,
    builder: (context) {
      final l10n = context.windowsAppsL10n;
      return DesktopDialog(
        title: l10n.windowsRemoveTitle,
        maxWidth: 440,
        actions: DialogActions(
          cancel: DialogActions.button(
            label: l10n.windowsCancel,
            onPressed: () => Navigator.pop(context, false),
          ),
          primary: DialogActions.button(
            label: l10n.windowsRemoveConfirm,
            isPrimary: true,
            isDestructive: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ),
        child: Text(
          l10n.windowsRemoveBody,
          style: const TextStyle(fontWeight: FontWeight.w400),
        ),
      );
    },
  );
  if (ok == true) await model.remove();
}
