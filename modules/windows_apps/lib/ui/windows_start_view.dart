import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:otter_windows_apps/l10n/l10n.dart';
import 'package:otter_windows_apps/services/windows_session.dart';
import 'package:otter_windows_apps/services/windows_window.dart';
import 'package:otter_windows_apps/ui/windows_window_view.dart';

/// A program started from the launcher: its window once it has one, and
/// what is happening until then.
class WindowsStartView extends StatelessWidget {
  const WindowsStartView({
    super.key,
    required this.slot,
    required this.session,
  });

  final ProgramSlot<WindowsWindow> slot;
  final WindowsSession session;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: slot,
    builder: (context, _) {
      if (slot.window case final window?) {
        return WindowsWindowView(key: ObjectKey(window), window: window);
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ListenableBuilder(
            listenable: session,
            builder: (context, _) => Text(
              _message(context.windowsAppsL10n),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.palette.secondaryText,
              ),
            ),
          ),
        ),
      );
    },
  );

  String _message(WindowsAppsLocalizations l10n) {
    final name = slot.name();
    if (slot.ended) {
      return session.lost ? l10n.windowsLost : l10n.windowsNoWindow(name);
    }
    return session.state == WindowsState.running
        ? l10n.windowsProgramStarting(name)
        : l10n.windowsStarting;
  }
}
