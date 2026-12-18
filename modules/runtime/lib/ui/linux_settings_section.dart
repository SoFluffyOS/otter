import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_runtime/l10n/generated/runtime_localizations.dart';
import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/debian/install_types.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';
import 'package:otter_runtime/view_models/window_libraries.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// The Linux page in Settings: installing and removing Debian, which
/// runtime a new Terminal uses and, where programs' windows show as Otter
/// windows, the [windows] libraries they need. Linux and Debian are names,
/// the same in every language.
SettingsSection linuxSettingsSection(
  RuntimeViewModel model, {
  WindowLibraries? windows,
}) => SettingsSection(
  label: 'Linux',
  id: 'linux',
  icon: LucideIcons.squareTerminal,
  listenable: model,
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
      if (model.installed && windows != null)
        SettingsItem(
          title: l10n.linuxWindows,
          keywords: l10n.linuxWindowsKeywords,
          builder: (context) => SettingsField(
            title: context.runtimeL10n.linuxWindows,
            child: _WindowsView(libraries: windows),
          ),
        ),
      SettingsItem(
        title: l10n.linuxAbout,
        keywords: l10n.linuxAboutKeywords,
        builder: (context) => SettingsField(
          title: context.runtimeL10n.linuxAbout,
          child: _Note(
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
    final locale = Localizations.localeOf(context).toLanguageTag();
    String size(int bytes) => _size(l10n, locale, bytes);
    return switch (model.status) {
      DebianAbsent(plan: null) => _Panel(
        text: l10n.linuxIntro,
        actions: [_action(l10n.linuxCheckSize, model.prepare, primary: true)],
      ),
      DebianPlanning() => _Panel(
        text: l10n.linuxReadingList,
        progress: null,
        actions: [_action(l10n.linuxCancel, model.cancel)],
      ),
      DebianAbsent(:final plan?) => _Panel(
        text: l10n.linuxPlan(
          plan.packages.length,
          size(plan.downloadBytes),
          size(plan.installedBytes),
        ),
        actions: [_action(l10n.linuxInstall, model.install, primary: true)],
      ),
      DebianInstalling(:final progress) => _Panel(
        text: _stepLabel(l10n, progress.step, progress.fraction),
        detail: _activity(l10n, progress.activity, progress.subject),
        progress: progress.fraction,
        actions: [_action(l10n.linuxCancel, model.cancel)],
      ),
      DebianInstalled(:final info) => _Panel(
        text: l10n.linuxInstalled(
          info.packages,
          _release(info.suite),
          info.architecture,
          DateFormat.yMMMd(locale).format(info.installedAt.toLocal()),
        ),
        actions: [
          _action(
            l10n.linuxRemove,
            () => _confirmRemove(context, model),
            destructive: true,
          ),
        ],
      ),
      DebianRemoving() => _Panel(text: l10n.linuxRemoving, progress: null),
      DebianFailed(:final message, :final details, :final removing) => _Panel(
        text: message,
        error: true,
        detail: details,
        actions: [
          if (removing)
            _action(l10n.linuxTryRemovingAgain, model.remove, primary: true)
          else
            _action(l10n.linuxTryAgain, model.prepare, primary: true),
          if (!removing) _action(l10n.linuxDismiss, model.dismiss),
        ],
      ),
    };
  }

  static Widget _action(
    String label,
    FutureOr<void> Function() onPressed, {
    bool primary = false,
    bool destructive = false,
  }) => Button(
    variant: destructive
        ? ButtonVariant.destructive
        : primary
        ? ButtonVariant.primary
        : ButtonVariant.secondary,
    label: label,
    onPressed: () => unawaited(Future.sync(onPressed)),
  );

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

class _WindowsView extends StatelessWidget {
  const _WindowsView({required this.libraries});

  final WindowLibraries libraries;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: libraries,
    builder: (context, _) {
      final l10n = context.runtimeL10n;
      return switch (libraries.state) {
        WindowLibrariesState.missing => _Panel(
          text: l10n.linuxWindowsMissing,
          actions: [
            _DebianStatusView._action(
              l10n.linuxWindowsInstall,
              libraries.install,
              primary: true,
            ),
          ],
        ),
        WindowLibrariesState.installing => _Panel(
          text: l10n.linuxWindowsInstalling,
          detail: libraries.activity,
          progress: null,
          actions: [
            _DebianStatusView._action(l10n.linuxCancel, libraries.cancel),
          ],
        ),
        WindowLibrariesState.installed => _Note(l10n.linuxWindowsInstalled),
        WindowLibrariesState.failed => _Panel(
          text: l10n.linuxWindowsFailed,
          error: true,
          detail: libraries.details,
          actions: [
            _DebianStatusView._action(
              l10n.linuxTryAgain,
              libraries.install,
              primary: true,
            ),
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

class _Panel extends StatelessWidget {
  const _Panel({
    required this.text,
    this.detail = '',
    this.progress = _none,
    this.actions = const [],
    this.error = false,
  });

  static const _none = -1.0;

  final String text;
  final String detail;

  /// From 0 to 1, null while unknown, or [_none] for no bar.
  final double? progress;
  final List<Widget> actions;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w400,
            color: error ? palette.error : null,
          ),
        ),
        if (progress != _none) ...[
          const SizedBox(height: 10),
          FluffyProgressBar(value: progress),
        ],
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            detail,
            maxLines: error ? 8 : 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: palette.secondaryText,
              fontFamily: error ? 'monospace' : null,
            ),
          ),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontWeight: FontWeight.w400,
      color: context.palette.secondaryText,
    ),
  );
}

/// [bytes] in megabytes, with the language's decimal mark.
String _size(RuntimeLocalizations l10n, String locale, int bytes) {
  final mb = bytes / 1e6;
  final number = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: mb >= 10 ? 0 : 1,
  );
  return l10n.linuxMegabytes(number.format(mb));
}

/// Debian's release as people know it, such as "Debian 13 (trixie)".
String _release(String suite) => switch (suite) {
  'bookworm' => 'Debian 12 (bookworm)',
  'trixie' => 'Debian 13 (trixie)',
  'forky' => 'Debian 14 (forky)',
  _ => 'Debian $suite',
};
