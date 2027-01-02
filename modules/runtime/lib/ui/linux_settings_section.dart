import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_runtime/l10n/generated/runtime_localizations.dart';
import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/debian/install_types.dart';
import 'package:otter_runtime/services/debian_folders.dart';
import 'package:otter_runtime/services/graphics_server.dart';
import 'package:otter_runtime/services/process_limit.dart';
import 'package:otter_runtime/services/shared_folders.dart';
import 'package:otter_runtime/view_models/debian_updates.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';
import 'package:otter_runtime/view_models/window_libraries.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// The Linux page's id in Settings.
const linuxPageId = 'linux';

/// The Linux page in Settings: installing and removing Debian, which
/// runtime a new Terminal uses and, where programs' windows show as Otter
/// windows, the [windows] libraries they need, and Android's [limit] on
/// their processes. Linux and Debian are names,
/// the same in every language.
SettingsSection linuxSettingsSection(
  RuntimeViewModel model, {
  WindowLibraries? windows,
  ProcessLimit? limit,
}) => SettingsSection(
  label: 'Linux',
  id: linuxPageId,
  icon: LucideIcons.squareTerminal,
  listenable: limit == null ? model : Listenable.merge([model, limit]),
  items: () {
    final l10n = runtimeL10n();
    return [
      SettingsItem(
        title: 'Debian',
        keywords: l10n.linuxDebianKeywords,
        builder: (_) => SettingsField(
          title: 'Debian',
          child: _DebianStatusView(model: model),
        ),
      ),
      if (model.installed)
        SettingsItem(
          title: l10n.linuxUpdates,
          keywords: l10n.linuxUpdatesKeywords,
          builder: (context) => SettingsField(
            title: context.runtimeL10n.linuxUpdates,
            child: _UpdatesView(updates: model.updates),
          ),
        ),
      if (model.installed)
        SettingsItem(
          title: l10n.linuxTerminalUses,
          keywords: l10n.linuxTerminalUsesKeywords,
          modified: !model.useDebian,
          reset: () => unawaited(model.setUseDebian(true)),
          builder: (context) => SettingsChoice<bool>(
            title: context.runtimeL10n.linuxTerminalUses,
            values: const [true, false],
            label: (debian) => debian ? 'Debian' : model.native.name,
            selected: model.useDebian,
            onSelect: (debian) => unawaited(model.setUseDebian(debian)),
          ),
        ),
      if (model.installed && model.hostFolders.folders.isNotEmpty)
        SettingsItem(
          title: l10n.linuxShared,
          keywords: l10n.linuxSharedKeywords,
          builder: (_) => _SharedView(model: model),
        ),
      if (model.installed && windows != null)
        SettingsItem(
          title: l10n.linuxWindows,
          keywords: l10n.linuxWindowsKeywords,
          builder: (context) => SettingsField(
            title: context.runtimeL10n.linuxWindows,
            child: _WindowsView(libraries: windows),
          ),
        ),
      if (model.installed && windows != null)
        SettingsItem(
          title: l10n.linuxSharp,
          keywords: l10n.linuxSharpKeywords,
          modified: model.sharpX11,
          reset: () => unawaited(model.setSharpX11(false)),
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsToggle(
                label: context.runtimeL10n.linuxSharp,
                icon: LucideIcons.scanText,
                value: model.sharpX11,
                onChange: (value) => unawaited(model.setSharpX11(value)),
              ),
              // In line with the switch's own words.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: InstallNote(context.runtimeL10n.linuxSharpBody),
              ),
            ],
          ),
        ),
      if (model.graphics case final graphics?
          when model.installed && windows != null)
        SettingsItem(
          title: l10n.linuxGraphics,
          keywords: l10n.linuxGraphicsKeywords,
          modified: model.useGraphics,
          reset: () => unawaited(model.setUseGraphics(false)),
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsToggle(
                label: context.runtimeL10n.linuxGraphics,
                icon: LucideIcons.box,
                value: model.useGraphics,
                onChange: (value) => unawaited(model.setUseGraphics(value)),
              ),
              // In line with the switch's own words.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: InstallNote(
                  model.useGraphics && graphics.state == GraphicsState.failed
                      ? context.runtimeL10n.linuxGraphicsFailed
                      : context.runtimeL10n.linuxGraphicsBody,
                ),
              ),
            ],
          ),
        ),
      if (model.microphone case final microphone?
          when model.installed && windows != null)
        SettingsItem(
          title: l10n.linuxMicrophone,
          keywords: l10n.linuxMicrophoneKeywords,
          modified: model.useMicrophone,
          reset: () => unawaited(model.setUseMicrophone(false)),
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsToggle(
                label: context.runtimeL10n.linuxMicrophone,
                icon: LucideIcons.mic,
                value: model.useMicrophone,
                onChange: (value) => unawaited(model.setUseMicrophone(value)),
              ),
              // In line with the switch's own words.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: model.microphoneRefused
                    ? InstallPanel(
                        text: context.runtimeL10n.linuxMicrophoneRefused,
                        actions: [
                          installAction(
                            context.runtimeL10n.linuxMicrophoneOpen,
                            microphone.openSettings,
                          ),
                        ],
                      )
                    : InstallNote(context.runtimeL10n.linuxMicrophoneBody),
              ),
            ],
          ),
        ),
      if (model.installed && windows != null)
        SettingsItem(
          title: l10n.linuxSandbox,
          keywords: l10n.linuxSandboxKeywords,
          modified: model.sandboxOff,
          reset: () => unawaited(model.setSandboxOff(false)),
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsToggle(
                label: context.runtimeL10n.linuxSandbox,
                icon: LucideIcons.shieldOff,
                value: model.sandboxOff,
                onChange: (value) => unawaited(model.setSandboxOff(value)),
              ),
              // In line with the switch's own words.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: InstallNote(context.runtimeL10n.linuxSandboxBody),
              ),
            ],
          ),
        ),
      if (limit != null && limit.on && model.installed)
        SettingsItem(
          title: l10n.linuxLimit,
          keywords: l10n.linuxLimitKeywords,
          builder: (context) => SettingsField(
            title: context.runtimeL10n.linuxLimit,
            child: InstallPanel(
              text: context.runtimeL10n.linuxLimitBody(ProcessLimit.allowed),
              actions: [
                installAction(
                  context.runtimeL10n.linuxLimitOpen,
                  limit.openOptions,
                ),
              ],
            ),
          ),
        ),
      SettingsItem(
        title: l10n.linuxAbout,
        keywords: l10n.linuxAboutKeywords,
        builder: (context) => SettingsField(
          title: context.runtimeL10n.linuxAbout,
          child: InstallNote(
            context.runtimeL10n.linuxAboutBody(
              model.installer.source,
              FluffyL10n.join(model.installer.nameservers),
            ),
          ),
        ),
      ),
    ];
  },
);

class _DebianStatusView extends StatelessWidget {
  const _DebianStatusView({required this.model});

  final RuntimeViewModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.runtimeL10n;
    String size(int bytes) => linuxSize(l10n, bytes);
    return switch (model.status) {
      DebianAbsent(plan: null) => InstallPanel(
        text: l10n.linuxIntro,
        actions: [
          installAction(l10n.linuxCheckSize, model.prepare, primary: true),
        ],
      ),
      DebianPlanning() => InstallPanel(
        text: l10n.linuxReadingList,
        progress: null,
        actions: [installAction(l10n.linuxCancel, model.cancel)],
      ),
      DebianAbsent(:final plan?) => InstallPanel(
        text: l10n.linuxPlan(
          plan.packages.length,
          size(plan.downloadBytes),
          size(plan.installedBytes),
        ),
        actions: [
          installAction(l10n.linuxInstall, model.install, primary: true),
        ],
      ),
      DebianInstalling(:final progress) => InstallPanel(
        text: _stepLabel(l10n, progress.step, progress.fraction),
        detail: _activity(l10n, progress.activity, progress.subject),
        progress: progress.fraction,
        actions: [installAction(l10n.linuxCancel, model.cancel)],
      ),
      DebianInstalled(:final info) => InstallPanel(
        text: l10n.linuxInstalled(
          info.packages,
          _release(info.suite),
          info.architecture,
          DateFormat.yMMMd(l10n.localeName).format(info.installedAt.toLocal()),
        ),
        actions: [
          installAction(
            l10n.linuxRemove,
            () => _confirmRemove(context, model),
            destructive: true,
            // Not from under apt.
            enabled: !model.updates.running,
          ),
        ],
      ),
      DebianRemoving() => InstallPanel(
        text: l10n.linuxRemoving,
        progress: null,
      ),
      DebianFailed(:final message, :final details, :final removing) =>
        InstallPanel(
          text: message,
          error: true,
          detail: details,
          actions: [
            if (removing)
              installAction(
                l10n.linuxTryRemovingAgain,
                model.remove,
                primary: true,
              )
            else
              installAction(l10n.linuxTryAgain, model.prepare, primary: true),
            if (!removing) installAction(l10n.linuxDismiss, model.dismiss),
          ],
        ),
    };
  }

  static String _stepLabel(
    RuntimeLocalizations l10n,
    InstallStep step,
    double? fraction,
  ) {
    final name = switch (step) {
      InstallStep.packageList => l10n.linuxStepPackageList,
      InstallStep.download => l10n.linuxStepDownload,
      InstallStep.unpack => l10n.linuxStepUnpack,
      InstallStep.configure => l10n.linuxStepConfigure,
      InstallStep.finish => l10n.linuxStepFinish,
    };
    return fraction == null
        ? name
        : l10n.linuxStepPercent(name, '${(fraction * 100).round()}');
  }

  static String _activity(
    RuntimeLocalizations l10n,
    InstallActivity activity,
    String subject,
  ) => switch (activity) {
    InstallActivity.starting => l10n.linuxActivityStarting,
    InstallActivity.downloadingFrom => l10n.linuxActivityDownloadingFrom(
      subject,
    ),
    InstallActivity.downloading => l10n.linuxActivityDownloading(subject),
    InstallActivity.unpacking => l10n.linuxActivityUnpacking(subject),
    InstallActivity.settingUp => l10n.linuxActivitySettingUp(subject),
    InstallActivity.finishing => l10n.linuxActivityFinishing,
  };
}

/// Updating Debian, and how the last time went.
class _UpdatesView extends StatelessWidget {
  const _UpdatesView({required this.updates});

  final DebianUpdates updates;

  @override
  Widget build(BuildContext context) {
    final l10n = context.runtimeL10n;
    final update = installAction(l10n.linuxUpdate, updates.start);
    return switch (updates.state) {
      DebianUpdatesIdle() => InstallPanel(
        text: l10n.linuxUpdatesBody,
        actions: [update],
      ),
      DebianUpdatesDownloading(:final activity) => InstallPanel(
        text: l10n.linuxUpdatesDownloading,
        detail: activity,
        progress: null,
        actions: [installAction(l10n.linuxCancel, updates.cancel)],
      ),
      DebianUpdatesInstalling(:final activity) => InstallPanel(
        text: l10n.linuxUpdatesInstalling,
        detail: activity,
        progress: null,
      ),
      DebianUpdatesDone(:final count) => InstallPanel(
        text: l10n.linuxUpdatesDone(count),
        actions: [update],
      ),
      DebianUpdatesFailed(:final details) => InstallPanel(
        text: l10n.linuxUpdatesFailed,
        error: true,
        detail: details,
        actions: [
          installAction(l10n.linuxTryAgain, updates.start, primary: true),
        ],
      ),
    };
  }
}

/// The device's folders, each with a switch.
class _SharedView extends StatelessWidget {
  const _SharedView({required this.model});

  final RuntimeViewModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.runtimeL10n;
    final HostFolders(:folders, :allowAccess) = model.hostFolders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsField(
          title: l10n.linuxShared,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              InstallNote(l10n.linuxSharedBody(debianSharedFolder)),
              if (allowAccess != null)
                InstallPanel(
                  text: l10n.linuxSharedNoAccess,
                  actions: [installAction(l10n.linuxSharedAllow, allowAccess)],
                ),
            ],
          ),
        ),
        for (final folder in folders)
          SettingsToggle(
            label: folder.labelOf(),
            icon: folder.icon,
            value: model.isShared(folder),
            onChange: (shared) =>
                unawaited(model.setShared(folder, shared: shared)),
          ),
      ],
    );
  }
}

class _WindowsView extends StatelessWidget {
  const _WindowsView({required this.libraries});

  final WindowLibraries libraries;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: libraries,
    builder: (context, _) {
      final l10n = context.runtimeL10n;
      return switch (libraries.state) {
        WindowLibrariesState.missing => InstallPanel(
          text: l10n.linuxWindowsMissing,
          actions: [
            installAction(
              l10n.linuxWindowsInstall,
              libraries.install,
              primary: true,
            ),
          ],
        ),
        WindowLibrariesState.installing => InstallPanel(
          text: l10n.linuxWindowsInstalling,
          detail: libraries.activity,
          progress: null,
          actions: [installAction(l10n.linuxCancel, libraries.cancel)],
        ),
        WindowLibrariesState.installed => InstallNote(
          l10n.linuxWindowsInstalled,
        ),
        WindowLibrariesState.failed => InstallPanel(
          text: l10n.linuxWindowsFailed,
          error: true,
          detail: libraries.details,
          actions: [
            installAction(l10n.linuxTryAgain, libraries.install, primary: true),
          ],
        ),
      };
    },
  );
}

Future<void> _confirmRemove(
  BuildContext context,
  RuntimeViewModel model,
) async {
  final ok = await DialogCard.show<bool>(
    context,
    builder: (context) {
      final l10n = context.runtimeL10n;
      return DesktopDialog(
        title: l10n.linuxRemoveTitle,
        maxWidth: 440,
        actions: DialogActions(
          cancel: DialogActions.button(
            label: l10n.linuxCancel,
            onPressed: () => Navigator.pop(context, false),
          ),
          primary: DialogActions.button(
            label: l10n.linuxRemoveConfirm,
            isPrimary: true,
            isDestructive: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ),
        child: Text(
          l10n.linuxRemoveBody,
          style: const TextStyle(fontWeight: FontWeight.w400),
        ),
      );
    },
  );
  if (ok == true) await model.remove();
}

/// Debian's release as people know it, such as "Debian 13 (trixie)".
String _release(String suite) => switch (suite) {
  'bookworm' => 'Debian 12 (bookworm)',
  'trixie' => 'Debian 13 (trixie)',
  'forky' => 'Debian 14 (forky)',
  _ => 'Debian $suite',
};

/// How far installing or updating Debian is, for the notification while the person is
/// in another app, or null when neither runs.
InstallNotice? linuxNotice(RuntimeViewModel model) => switch (model.status) {
  DebianInstalling(:final progress) => (
    title: runtimeL10n().linuxNotice,
    progress: progress.fraction,
  ),
  _ when model.updates.running => (
    title: runtimeL10n().linuxUpdatesNotice,
    progress: null,
  ),
  _ => null,
};
