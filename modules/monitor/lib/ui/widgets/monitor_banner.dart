import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_monitor/l10n/l10n.dart';
import 'package:otter_monitor/view_models/view_models.dart';

/// A small bar over the desktop. On the phone while Otter shows on a monitor,
/// or when a monitor could show it: one tap back to the touchpad, or to open
/// there. On the monitor when something opened on the phone.
class MonitorBanner extends StatelessWidget {
  const MonitorBanner({super.key, required this.monitor});

  final MonitorViewModel monitor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final l10n = context.monitorL10n;
    final gone = switch (monitor.problemName) {
      final name? => l10n.monitorGone(name),
      null => l10n.monitorGoneUnnamed,
    };
    final (icon, text, detail, action, onAction) = switch (monitor) {
      MonitorViewModel(problem: MonitorProblem.notAllowed) => (
        LucideIcons.monitorX,
        l10n.monitorNotAllowed,
        null,
        l10n.monitorOk,
        monitor.dismissProblem,
      ),
      MonitorViewModel(problem: MonitorProblem.gone) => (
        LucideIcons.unplug,
        gone,
        null,
        l10n.monitorOk,
        monitor.dismissProblem,
      ),
      MonitorViewModel(problem: MonitorProblem.unplugged) => (
        LucideIcons.unplug,
        gone,
        l10n.monitorUnpluggedDetail,
        l10n.monitorOk,
        monitor.dismissProblem,
      ),
      MonitorViewModel(openedOnPhone: true) => (
        LucideIcons.smartphone,
        l10n.monitorLookAtPhone,
        l10n.monitorLookAtPhoneDetail,
        l10n.monitorOk,
        () => monitor.openedOnPhone = false,
      ),
      MonitorViewModel(beside: true, :final open) => (
        LucideIcons.monitor,
        switch (open) {
          final open? => l10n.monitorShowingOn(open.name),
          null => l10n.monitorShowingUnnamed,
        },
        null,
        l10n.monitorTouchpad,
        monitor.useTouchpad,
      ),
      MonitorViewModel(:final offer?) => (
        LucideIcons.monitor,
        l10n.monitorAttached(offer.name),
        null,
        l10n.monitorOpenThere,
        () => monitor.openOn(offer),
      ),
      MonitorViewModel(:final mirroring?) => (
        LucideIcons.copy,
        l10n.monitorMirrors(mirroring.name),
        l10n.monitorMirrorsDetail,
        l10n.monitorOk,
        monitor.hushMirroring,
      ),
      _ => (null, '', null, '', null),
    };
    if (icon == null || onAction == null) return const SizedBox.shrink();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: GlassPanel(
          radius: 16,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(
              spacing: 10,
              children: [
                Icon(icon, size: 18, color: palette.primary),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      if (detail != null)
                        Text(
                          detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                DesktopButton(
                  onPressed: onAction,
                  background: palette.selected,
                  color: palette.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    action,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
