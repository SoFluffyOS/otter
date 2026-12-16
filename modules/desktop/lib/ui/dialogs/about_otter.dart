import 'package:material_ui/material_ui.dart';
import 'package:otter_desktop/services/services.dart';
import 'package:otter_desktop/ui/widgets/otter_mark.dart';
import 'package:otter_desktop/view_models/view_models.dart';

Future<void> showOtterInfo(BuildContext context, DesktopViewModel model) async {
  final settings = await showDialog<bool>(
    context: context,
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
    final colors = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.all(14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [
              const OtterMark(size: 54),
              const SizedBox(height: 14),
              Text(
                'Otter',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: .w700),
              ),
              Text(
                'Local desktop preview',
                style: TextStyle(color: colors.primary, fontWeight: .w600),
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
                      TextButton(
                        onPressed: storage.flush,
                        child: const Text('Retry saving'),
                      ),
                    ],
                  ),
                },
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'Otter',
                    ),
                    child: const Text('Licenses'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Settings'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
