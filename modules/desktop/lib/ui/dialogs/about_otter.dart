import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';
import 'package:otter_desktop/services/services.dart';
import 'package:otter_desktop/ui/dialogs/licenses.dart';
import 'package:otter_desktop/ui/widgets/otter_mark.dart';
import 'package:otter_desktop/view_models/view_models.dart';

Future<void> showOtterInfo(BuildContext context, DesktopViewModel model) async {
  final settings = await DialogCard.show<bool>(
    context,
    builder: (_) => _AboutOtter(storage: model.storage),
  );
  if (context.mounted && settings == true) {
    model.openSettings();
  }
}

class _AboutOtter extends StatelessWidget {
  const _AboutOtter({required this.storage});

  final DesktopStorage storage;

  @override
  Widget build(BuildContext context) {
    return DesktopDialog(
      maxWidth: 390,
      actions: DialogActions(
        cancel: DialogActions.button(
          label: 'Licenses',
          onPressed: () => showLicenses(context),
        ),
        secondary: DialogActions.button(
          label: 'Settings',
          onPressed: () => Navigator.pop(context, true),
        ),
        primary: DialogActions.button(
          label: 'Done',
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
            'Local desktop preview',
            style: TextStyle(color: context.palette.primary, fontWeight: .w600),
          ),
          const SizedBox(height: 16),
          const Text(
            'Browse offline samples in Files. Edit a copy in Notes or start a new draft with the plus button. Closing a note or exiting Otter clears the text.',
          ),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: storage,
            builder: (context, _) => switch (storage.state) {
              StorageState.ready => const Text(
                'Preferences and saved window layouts stay on this device. No account is needed.',
              ),
              StorageState.temporary => const Text(
                'Device storage is unavailable. Settings and layouts will last for this session only.',
              ),
              StorageState.writeFailed => Column(
                crossAxisAlignment: .start,
                children: [
                  const Text('Some changes could not be saved.'),
                  const SizedBox(height: 8),
                  Button(
                    variant: ButtonVariant.ghost,
                    onPressed: storage.flush,
                    label: 'Retry saving',
                  ),
                ],
              ),
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Otter is free software under the GNU General Public License, version 3. Parts it includes keep their own licenses, listed under Licenses.',
            style: TextStyle(color: context.palette.secondaryText),
          ),
        ],
      ),
    );
  }
}
