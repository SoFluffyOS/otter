import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_windows_apps/l10n/l10n.dart';
import 'package:otter_windows_apps/services/windows_runtime.dart';
import 'package:otter_windows_apps/services/windows_session.dart';
import 'package:otter_windows_apps/services/windows_slot.dart';
import 'package:otter_windows_apps/ui/windows_settings_section.dart';
import 'package:otter_windows_apps/ui/windows_window_view.dart';

/// A program started from the launcher: its window once it has one, and
/// what is happening or what is missing until then.
class WindowsStartView extends StatelessWidget {
  const WindowsStartView({
    super.key,
    required this.slot,
    required this.session,
    this.runtime,
    this.onInstall,
  });

  final WindowsSlot slot;
  final WindowsSession session;
  final WindowsRuntimeInstall? runtime;

  /// Installs the runtime with the given file in it.
  final Future<void> Function(String file)? onInstall;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: slot,
    builder: (context, _) {
      if (slot.window case final window?) {
        return WindowsWindowView(key: ObjectKey(window), window: window);
      }
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ListenableBuilder(
            listenable: Listenable.merge([session, runtime]),
            builder: (context, _) {
              final l10n = context.windowsAppsL10n;
              if (slot.missing case final file? when !slot.repaired && !_lost) {
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _missing(l10n, file),
                );
              }
              return Text(
                _message(l10n),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: context.palette.secondaryText,
                ),
              );
            },
          ),
        ),
      );
    },
  );

  bool get _lost => slot.ended && session.lost;

  /// Tells that the program lacks [file], and offers what brings it.
  Widget _missing(WindowsAppsLocalizations l10n, String file) {
    final name = slot.name();
    final runtime = this.runtime;
    if (runtime == null || !WindowsRuntime.has(file)) {
      return InstallPanel(text: l10n.windowsMissing(name, file));
    }
    Future<void> install() async => onInstall?.call(file);

    String size(int bytes) => windowsMegabytes(l10n, bytes);
    return switch (runtime.status) {
      RuntimeIdle() => InstallPanel(
        text: l10n.windowsMissingRuntime(
          name,
          file,
          size(runtime.source(runtime.lacking(file)).size),
        ),
        actions: [
          installAction(l10n.windowsRuntimeInstall, install, primary: true),
        ],
      ),
      RuntimeDownloading(:final done, :final total) => InstallPanel(
        text: l10n.windowsRuntimeDownloading,
        detail: l10n.windowsAmount(size(done), size(total)),
        progress: done / total,
        actions: [installAction(l10n.windowsPause, runtime.cancel)],
      ),
      RuntimeInstalling() => InstallPanel(
        text: l10n.windowsRuntimeInstalling,
        progress: null,
      ),
      RuntimeFailed(:final failure) => InstallPanel(
        text: windowsProblem(l10n, failure),
        error: true,
        detail: failure.details,
        actions: [installAction(l10n.windowsTryAgain, install, primary: true)],
      ),
    };
  }

  String _message(WindowsAppsLocalizations l10n) {
    final name = slot.name();
    if (_lost) return l10n.windowsLost;
    if (slot.repaired) return l10n.windowsRepaired(name);
    if (slot.unknown) return l10n.windowsNoProgram(name);
    if (slot.ended) return l10n.windowsNoWindow(name);
    return session.state == WindowsState.running
        ? l10n.windowsProgramStarting(name)
        : l10n.windowsStarting;
  }
}
