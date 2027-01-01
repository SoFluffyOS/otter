import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_linux_apps/l10n/l10n.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/ui/linux_window_view.dart';
import 'package:otter_programs/otter_programs.dart';

/// The program's window in [slot], or a line saying it is starting or
/// ended without one.
class ProgramStartView extends StatelessWidget {
  const ProgramStartView({super.key, required this.slot});

  final ProgramSlot<LinuxWindow> slot;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: slot,
    builder: (context, _) {
      if (slot.window case final window?) {
        return LinuxWindowView(key: ObjectKey(window), window: window);
      }
      final l10n = context.linuxAppsL10n;
      final name = slot.name();
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            switch (slot) {
              ProgramSlot(refused: true) => l10n.programRefused(name),
              ProgramSlot(ended: true) => l10n.programEnded(name),
              _ => l10n.programStarting(name),
            },
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.palette.secondaryText,
            ),
          ),
        ),
      );
    },
  );
}
