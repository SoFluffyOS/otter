import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/linux_apps_localizations.dart';

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> linuxAppsL10nDelegates = [
  FluffyL10n.fallback(LinuxAppsLocalizations.delegate),
];

/// This module's strings in the language on screen, outside widgets.
LinuxAppsLocalizations linuxAppsL10n() =>
    lookupLinuxAppsLocalizations(FluffyL10n.current);

extension LinuxAppsL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [linuxAppsL10nDelegates] gets them in the language on
  /// screen.
  LinuxAppsLocalizations get linuxAppsL10n =>
      Localizations.of<LinuxAppsLocalizations>(this, LinuxAppsLocalizations) ??
      lookupLinuxAppsLocalizations(FluffyL10n.current);
}
