import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:otter_desktop/ui/widgets/widgets.dart';
import 'package:otter_desktop/view_models/view_models.dart';

/// The local single-screen desktop. The application owns [model].
class OtterDesktop extends StatelessWidget {
  const OtterDesktop({super.key, required this.model});

  final DesktopViewModel model;

  Widget _icon(AppId id, double size) {
    final (glyph, color) = switch (id) {
      DesktopViewModel.notes => (
        Icons.edit_note_rounded,
        const Color(0xff108a80),
      ),
      DesktopViewModel.files => (Icons.folder_rounded, const Color(0xffe49325)),
      DesktopViewModel.settings => (
        Icons.settings_rounded,
        const Color(0xff59657d),
      ),
      _ => (Icons.apps_rounded, model.preferences.style.accent),
    };

    return AppTile(glyph, color, size: size);
  }

  @override
  Widget build(BuildContext context) => FluffyDesktop(
    controller: model.controller,
    preferences: model.preferences,
    onReady: (_) => model.start(),
    settingsId: DesktopViewModel.settings,
    iconBuilder: _icon,
    systemTrayBuilder: (_) => OtterTray(model: model),
    minimizeOnBack: true,
  );
}
