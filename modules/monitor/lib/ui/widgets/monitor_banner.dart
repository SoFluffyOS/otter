import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_monitor/view_models/view_models.dart';

/// A small bar over the phone's own desktop while Otter also shows on a
/// monitor, or when a monitor could show it: one tap back to the touchpad,
/// or to open there.
class MonitorBanner extends StatelessWidget {
  const MonitorBanner({super.key, required this.monitor});

  final MonitorViewModel monitor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final name = monitor.problemName;
    final (icon, text, detail, action, onAction) = switch (monitor) {
      MonitorViewModel(problem: MonitorProblem.notAllowed) => (
        LucideIcons.monitorX,
        "This phone doesn't let Otter show on the monitor",
        null,
        'OK',
        monitor.dismissProblem,
      ),
      MonitorViewModel(problem: MonitorProblem.gone) => (
        LucideIcons.unplug,
        "$name isn't connected anymore",
        null,
        'OK',
        monitor.dismissProblem,
      ),
      MonitorViewModel(problem: MonitorProblem.unplugged) => (
        LucideIcons.unplug,
        "$name isn't connected anymore",
        'Its windows come back when you plug it in again.',
        'OK',
        monitor.dismissProblem,
      ),
      MonitorViewModel(showing: true, :final open) => (
        LucideIcons.monitor,
        'Otter is on ${open?.name ?? 'the monitor'}',
        null,
        'Touchpad',
        monitor.useTouchpad,
      ),
      MonitorViewModel(:final offer?) => (
        LucideIcons.monitor,
        '${offer.name} is attached',
        null,
        'Open there',
        () => monitor.openOn(offer),
      ),
      MonitorViewModel(:final mirroring?) => (
        LucideIcons.copy,
        '${mirroring.name} mirrors this phone',
        "This phone doesn't let apps open there.",
        'OK',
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
