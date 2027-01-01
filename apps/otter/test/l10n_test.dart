import 'dart:io';

import 'package:fluffy_l10n/checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Otter's modules keep every string a person reads in their ARB files.
void main() {
  final root = Directory('../..');

  test('no English is typed into the modules\' widgets', () {
    final found = typedEnglish(
      root,
      [
        'modules/android_apps/lib',
        'modules/desktop/lib',
        'modules/runtime/lib',
        'modules/monitor/lib',
        'modules/linux_apps/lib',
        'modules/updates/lib',
        'modules/windows_apps/lib',
      ],
      allowed: {
        // Otter's name, the same in every language.
        'modules/desktop/lib/ui/widgets/otter_tray.dart': {'Otter'},
        'modules/desktop/lib/ui/dialogs/about_otter.dart': {'Otter'},
        // The page and the setting are named after Linux and Debian.
        'modules/runtime/lib/ui/linux_settings_section.dart': {
          'Linux',
          'Debian',
        },
        // A Linux window without a title is named after Linux.
        'modules/linux_apps/lib/ui/linux_window_view.dart': {'Linux'},
        // The page is named after Windows.
        'modules/windows_apps/lib/ui/windows_settings_section.dart': {
          'Windows',
        },
        // Files opens a file with Windows.
        'modules/windows_apps/lib/services/windows_apps.dart': {'Windows'},
      },
    );
    expect(found, isEmpty);
  });

  test('every translation matches the English', () {
    expect(
      arbProblems(root, [
        'modules/android_apps/lib/l10n/arb',
        'modules/desktop/lib/l10n/arb',
        'modules/runtime/lib/l10n/arb',
        'modules/monitor/lib/l10n/arb',
        'modules/linux_apps/lib/l10n/arb',
        'modules/updates/lib/l10n/arb',
        'modules/windows_apps/lib/l10n/arb',
      ]),
      isEmpty,
    );
  });
}
