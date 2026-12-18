import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_linux_apps/l10n/l10n.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/ui/linux_window_view.dart';

/// Where a program started from the launcher shows: its window once it
/// opens one, and what is happening until then.
class ProgramSlot extends ChangeNotifier {
  ProgramSlot(this.name, {this._window});

  /// The program's name, in the language on screen.
  final String Function() name;

  /// The program's window, once it opened one.
  LinuxWindow? get window => _window;
  LinuxWindow? _window;
  set window(LinuxWindow? value) {
    _window = value;
    notifyListeners();
  }

  /// Whether the program ended, or seems to have, without a window.
  bool get ended => _ended;
  bool _ended = false;
  set ended(bool value) {
    if (value == _ended) return;
    _ended = value;
    notifyListeners();
  }
}

/// The program's window in [slot], or a line saying it is starting or
/// ended without one.
class ProgramStartView extends StatelessWidget {
  const ProgramStartView({super.key, required this.slot});

  final ProgramSlot slot;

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
            slot.ended ? l10n.programEnded(name) : l10n.programStarting(name),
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
