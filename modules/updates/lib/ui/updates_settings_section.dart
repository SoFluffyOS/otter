import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_updates/l10n/l10n.dart';
import 'package:otter_updates/ui/release_notes.dart';
import 'package:otter_updates/view_models/updates_view_model.dart';

/// The id of the Updates page in Settings.
const updatesPageId = 'updates';

/// The Updates page in Settings: whether a newer Otter is out, what's new in
/// it, and whether Otter asks by itself.
SettingsSection updatesSettingsSection(UpdatesViewModel model) =>
    _UpdatesSection(
      icon: LucideIcons.refreshCw,
      listenable: model,
      items: () {
        final l10n = updatesL10n();
        return [
          SettingsItem(
            title: l10n.updatesVersion,
            keywords: l10n.updatesVersionKeywords,
            builder: (context) => SettingsField(
              title: context.updatesL10n.updatesVersion,
              child: _StatusView(model: model),
            ),
          ),
          SettingsItem(
            title: l10n.updatesChecks,
            keywords: l10n.updatesVersionKeywords,
            modified: !model.checks,
            reset: () => model.turnChecks(on: true),
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SettingsToggle(
                  label: context.updatesL10n.updatesChecks,
                  icon: LucideIcons.calendarSync,
                  value: model.checks,
                  onChange: (on) => model.turnChecks(on: on),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: InstallNote(context.updatesL10n.updatesChecksDetail),
                ),
              ],
            ),
          ),
          if (model.release case final release?)
            SettingsItem(
              title: l10n.updatesWhatsNew('${release.version}'),
              builder: (context) => SettingsField(
                title: context.updatesL10n.updatesWhatsNew(
                  '${release.version}',
                ),
                child: release.notes.trim().isEmpty
                    ? InstallNote(context.updatesL10n.updatesNoNotes)
                    : ReleaseNotes(release.notes),
              ),
            ),
        ];
      },
    );

/// A [SettingsSection] whose name is looked up each time Settings shows it.
class _UpdatesSection extends SettingsSection {
  const _UpdatesSection({
    required super.icon,
    required super.items,
    super.listenable,
  }) : super(label: '', id: updatesPageId);

  @override
  String get label => updatesL10n().updatesPage;
}

class _StatusView extends StatelessWidget {
  const _StatusView({required this.model});

  final UpdatesViewModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.updatesL10n;
    final version = '${model.version}';
    final release = '${model.release?.version}';
    Widget page({bool primary = false}) => installAction(
      l10n.updatesDownloadPage,
      model.openRelease,
      primary: primary,
    );
    return switch (model.phase) {
      UpdatePhase.idle || UpdatePhase.latest => InstallPanel(
        text: model.phase == UpdatePhase.idle
            ? l10n.updatesHave(version)
            : l10n.updatesLatest(version),
        actions: [installAction(l10n.updatesCheckNow, model.check)],
      ),
      UpdatePhase.checking => InstallPanel(
        text: l10n.updatesChecking,
        progress: null,
      ),
      UpdatePhase.available when model.installer == null => InstallPanel(
        text: l10n.updatesOutByHand(release, version),
        actions: [page(primary: true)],
      ),
      UpdatePhase.available => InstallPanel(
        text: l10n.updatesOut(release, version),
        actions: [
          installAction(l10n.updatesInstall, model.install, primary: true),
        ],
      ),
      UpdatePhase.downloading => InstallPanel(
        text: l10n.updatesDownloading(release),
        progress: model.progress,
        actions: [installAction(l10n.updatesStop, model.cancel)],
      ),
      UpdatePhase.verifying => InstallPanel(
        text: l10n.updatesVerifying,
        progress: null,
      ),
      UpdatePhase.confirming => InstallPanel(
        text: l10n.updatesConfirming(release),
        actions: [installAction(l10n.updatesAskAgain, model.install)],
      ),
      UpdatePhase.failed => InstallPanel(
        text: _problem(l10n),
        error: true,
        actions: [
          installAction(
            l10n.updatesTryAgain,
            model.problem == UpdateProblem.check ? model.check : model.install,
            primary: true,
          ),
          if (model.problem != UpdateProblem.check) page(),
        ],
      ),
    };
  }

  String _problem(UpdatesLocalizations l10n) => switch (model.problem) {
    UpdateProblem.check || null => l10n.updatesProblemCheck,
    UpdateProblem.download => l10n.updatesProblemDownload,
    UpdateProblem.space => l10n.updatesProblemSpace,
    UpdateProblem.checksum => l10n.updatesProblemChecksum,
    UpdateProblem.missing => l10n.updatesProblemMissing,
    UpdateProblem.install => l10n.updatesProblemInstall,
  };
}
