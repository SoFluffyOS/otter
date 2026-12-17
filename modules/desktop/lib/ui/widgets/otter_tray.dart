import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
      final tip = switch (model.storage.state) {
        StorageState.ready => 'About Otter',
        StorageState.temporary => 'Settings apply to this session only',
        StorageState.writeFailed => 'Some changes could not be saved',
      };

      final ready = model.storage.state == StorageState.ready;

      return DesktopButton(
        tooltip: tip,
        semanticLabel: ready ? tip : 'Otter. $tip',
        onPressed: () => showOtterInfo(context, model),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
