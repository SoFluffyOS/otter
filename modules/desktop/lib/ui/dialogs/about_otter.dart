import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';
import 'package:otter_desktop/l10n/l10n.dart';
import 'package:otter_desktop/services/services.dart';
import 'package:otter_desktop/ui/dialogs/licenses.dart';
import 'package:otter_desktop/ui/widgets/otter_mark.dart';
import 'package:otter_desktop/view_models/view_models.dart';

Future<void> showOtterInfo(BuildContext context, DesktopViewModel model) async {
  final settings = await DialogCard.show<bool>(
    context,
    builder: (_) => _AboutOtter(
      storage: model.storage,
      keepsNotes: model.noteStore != null,
    ),
  );
  if (context.mounted && settings == true) {
    model.openSettings();
  }
}

class _AboutOtter extends StatelessWidget {
  const _AboutOtter({required this.storage, required this.keepsNotes});

  final DesktopStorage storage;
  final bool keepsNotes;

  @override
  Widget build(BuildContext context) {
    final l10n = context.otterDesktopL10n;
    return DesktopDialog(
      maxWidth: 390,
      actions: DialogActions(
        cancel: DialogActions.button(
          label: l10n.aboutLicenses,
          onPressed: () => showLicenses(context),
        ),
        secondary: DialogActions.button(
          label: l10n.aboutSettings,
          onPressed: () => Navigator.pop(context, true),
        ),
        primary: DialogActions.button(
          label: l10n.aboutDone,
          isPrimary: true,
          onPressed: () => Navigator.pop(context),
        ),
      ),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          const OtterMark(size: 54),
          const SizedBox(height: 14),
          Text('Otter', style: context.fluffyTheme.typography.title1),
          Text(
            l10n.aboutTagline,
            style: TextStyle(color: context.palette.primary, fontWeight: .w600),
          ),
          const SizedBox(height: 16),
          Text(keepsNotes ? l10n.aboutIntro : l10n.aboutIntroMemory),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: storage,
            builder: (context, _) => switch (storage.state) {
              StorageState.ready => Text(l10n.aboutStorageReady),
              StorageState.temporary => Text(l10n.aboutStorageTemporary),
              StorageState.writeFailed => Column(
                crossAxisAlignment: .start,
                children: [
                  Text(l10n.aboutStorageWriteFailed),
                  const SizedBox(height: 8),
                  Button(
                    variant: ButtonVariant.ghost,
                    onPressed: storage.flush,
                    label: l10n.aboutRetrySaving,
                  ),
                ],
              ),
            },
          ),
          const SizedBox(height: 14),
          Text(
            l10n.aboutLicense,
            style: TextStyle(color: context.palette.secondaryText),
          ),
        ],
      ),
    );
  }
}
