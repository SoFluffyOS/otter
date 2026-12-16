import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:material_ui/material_ui.dart';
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

      return Tooltip(
        message: tip,
        excludeFromSemantics: true,
        child: TextButton.icon(
          onPressed: () => showOtterInfo(context, model),
          icon: switch (model.storage.state) {
            StorageState.ready => const OtterMark(size: 24),
            _ => const Icon(Icons.info_outline_rounded, size: 20),
          },
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          label: Text(
            'Otter',
            semanticsLabel: model.storage.state == StorageState.ready
                ? tip
                : 'Otter. $tip',
            style: TextStyle(
              fontFamily: DesktopStyle.font,
              fontWeight: .w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      );
    },
  );
}
