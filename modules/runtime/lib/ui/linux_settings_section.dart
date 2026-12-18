import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_runtime/services/debian/install_types.dart';
import 'package:otter_runtime/view_models/runtime_view_model.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// The Linux page in Settings: installing and removing Debian, and which
/// runtime a new Terminal uses.
SettingsSection linuxSettingsSection(RuntimeViewModel model) => SettingsSection(
  label: 'Linux',
  icon: LucideIcons.squareTerminal,
  listenable: model,
  items: () => [
    SettingsItem(
      title: 'Debian',
      keywords:
          'linux debian proot apt packages install remove download '
          'size storage',
      builder: (_) => SettingsField(
        title: 'Debian',
        child: _DebianStatusView(model: model),
      ),
    ),
    if (model.installed)
      SettingsItem(
        title: 'Terminal uses',
        keywords: 'runtime shell device tools toybox debian',
        modified: !model.useDebian,
        reset: () => unawaited(model.setUseDebian(true)),
        builder: (_) => SettingsChoice<bool>(
          title: 'Terminal uses',
          values: const [true, false],
          label: (debian) => debian ? 'Debian' : model.native.name,
          selected: model.useDebian,
          onSelect: (debian) => unawaited(model.setUseDebian(debian)),
        ),
      ),
    SettingsItem(
      title: 'About Debian in Otter',
      keywords: 'license gpl source proot dns name servers privacy',
      builder: (_) => SettingsField(
        title: 'About Debian in Otter',
        child: _Note(
          'Packages come unchanged from ${model.installer.source}, and each '
          'keeps its own license, listed in /usr/share/doc inside Debian. '
          'Otter runs them with PRoot, which is free software under the GNU '
          'GPL, version 2. PRoot is not a security boundary: programs in '
          'Debian can reach Otter\'s own files. Your shared storage is not '
          'visible inside. Debian looks up names through '
          '${model.installer.nameservers.join(' and ')}; edit '
          '/etc/resolv.conf inside Debian to change that. A Terminal opened '
          'after you change these settings uses the new choice.',
        ),
      ),
    ),
  ],
);

class _DebianStatusView extends StatelessWidget {
  const _DebianStatusView({required this.model});

  final RuntimeViewModel model;

  @override
  Widget build(BuildContext context) => switch (model.status) {
    DebianAbsent(plan: null) => _Panel(
      text:
          'Run Linux programs and install more with apt in the Terminal. '
          'Otter downloads Debian 13 from Debian\'s own servers and runs it '
          'without root access. Nothing is downloaded until you continue.',
      actions: [_action('Check download size', model.prepare, primary: true)],
    ),
    DebianPlanning() => _Panel(
      text: 'Reading Debian\'s package list…',
      progress: null,
      actions: [_action('Cancel', model.cancel)],
    ),
    DebianAbsent(:final plan?) => _Panel(
      text:
          '${plan.packages.length} packages: ${_size(plan.downloadBytes)} to '
          'download, about ${_size(plan.installedBytes)} on this device.',
      actions: [_action('Install Debian', model.install, primary: true)],
    ),
    DebianInstalling(:final progress) => _Panel(
      text: _stepLabel(progress.step, progress.fraction),
      detail: progress.detail,
      progress: progress.fraction,
      actions: [_action('Cancel', model.cancel)],
    ),
    DebianInstalled(:final info) => _Panel(
      text:
          '${_release(info.suite)} for ${info.architecture}, installed '
          '${_date(info.installedAt)} with ${info.packages} packages. Use '
          'apt in the Terminal to add more.',
      actions: [
        _action(
          'Remove Debian',
          () => _confirmRemove(context, model),
          destructive: true,
        ),
      ],
    ),
    DebianRemoving() => const _Panel(text: 'Removing Debian…', progress: null),
    DebianFailed(:final message, :final details, :final removing) => _Panel(
      text: message,
      error: true,
      detail: details,
      actions: [
        if (removing)
          _action('Try removing again', model.remove, primary: true)
        else
          _action('Try again', model.prepare, primary: true),
        if (!removing) _action('Dismiss', model.dismiss),
      ],
    ),
  };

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

  static String _stepLabel(InstallStep step, double? fraction) {
    final name = switch (step) {
      InstallStep.packageList => 'Reading the package list',
      InstallStep.download => 'Downloading',
      InstallStep.unpack => 'Unpacking',
      InstallStep.configure => 'Setting up',
      InstallStep.finish => 'Finishing',
    };
    return fraction == null ? name : '$name, ${(fraction * 100).round()} %';
  }
}

Future<void> _confirmRemove(
  BuildContext context,
  RuntimeViewModel model,
) async {
  final ok = await DialogCard.show<bool>(
    context,
    builder: (context) => DesktopDialog(
      title: 'Remove Debian?',
      maxWidth: 440,
      actions: DialogActions(
        cancel: DialogActions.button(
          label: 'Cancel',
          onPressed: () => Navigator.pop(context, false),
        ),
        primary: DialogActions.button(
          label: 'Remove',
          isPrimary: true,
          isDestructive: true,
          onPressed: () => Navigator.pop(context, true),
        ),
      ),
      child: const Text(
        'Everything inside Debian is deleted, including programs you added '
        'and files in its folders. Terminals that use it stop working.',
        style: TextStyle(fontWeight: FontWeight.w400),
      ),
    ),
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

String _size(int bytes) {
  final mb = bytes / 1e6;
  return mb >= 10 ? '${mb.round()} MB' : '${mb.toStringAsFixed(1)} MB';
}

String _date(DateTime at) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final local = at.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}

/// Debian's release as people know it, such as "Debian 13 (trixie)".
String _release(String suite) => switch (suite) {
  'bookworm' => 'Debian 12 (bookworm)',
  'trixie' => 'Debian 13 (trixie)',
  'forky' => 'Debian 14 (forky)',
  _ => 'Debian $suite',
};
