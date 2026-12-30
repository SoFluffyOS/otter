import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/windows_apps_localizations.dart';

export 'generated/windows_apps_localizations.dart'
    show WindowsAppsLocalizations;

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> windowsAppsL10nDelegates = [
  FluffyL10n.fallback(WindowsAppsLocalizations.delegate),
];

/// This module's strings in the language on screen, outside widgets.
WindowsAppsLocalizations windowsAppsL10n() =>
    lookupWindowsAppsLocalizations(FluffyL10n.current);

extension WindowsAppsL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [windowsAppsL10nDelegates] gets them in the language on
  /// screen.
  WindowsAppsLocalizations get windowsAppsL10n =>
      Localizations.of<WindowsAppsLocalizations>(
        this,
        WindowsAppsLocalizations,
      ) ??
      lookupWindowsAppsLocalizations(FluffyL10n.current);
}
