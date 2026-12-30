import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_desktop/l10n/l10n.dart';
import 'package:otter_desktop/services/services.dart';
import 'package:otter_desktop/ui/dialogs/about_otter.dart';
import 'package:otter_desktop/ui/widgets/otter_mark.dart';
import 'package:otter_desktop/view_models/view_models.dart';

class OtterTray extends StatelessWidget {
  const OtterTray({super.key, required this.model});

  final DesktopViewModel model;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model.storage,
    builder: (context, _) {
      final l10n = context.otterDesktopL10n;
      final tip = switch (model.storage.state) {
        StorageState.ready => l10n.trayAbout,
        StorageState.temporary => l10n.trayTemporary,
        StorageState.writeFailed => l10n.trayWriteFailed,
      };

      final ready = model.storage.state == StorageState.ready;
      final low = DockTray.of(context)?.overClock ?? false;

      return DesktopButton(
        tooltip: tip,
        semanticLabel: ready ? tip : l10n.trayStatusLabel(tip),
        onPressed: () => showOtterInfo(context, model),
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: low ? 0 : 6),
        child: Row(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            if (ready)
              const OtterMark(size: 24)
            else
              const Icon(LucideIcons.info, size: 20),
            const Text(
              'Otter',
              semanticsLabel: '',
              style: TextStyle(fontWeight: .w700),
            ),
          ],
        ),
      );
    },
  );
}
