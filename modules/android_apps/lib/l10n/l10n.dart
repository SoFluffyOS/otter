import 'package:fluffy_game_controls/fluffy_game_controls.dart'
    show gameControlsLocalizationsDelegates;
import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/android_apps_localizations.dart';

export 'generated/android_apps_localizations.dart'
    show AndroidAppsLocalizations;

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> androidAppsL10nDelegates = [
  FluffyL10n.fallback(AndroidAppsLocalizations.delegate),
  ...gameControlsLocalizationsDelegates,
];

/// This module's strings in the language on screen, outside widgets.
AndroidAppsLocalizations androidAppsL10n() =>
    lookupAndroidAppsLocalizations(FluffyL10n.current);

extension AndroidAppsL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [androidAppsL10nDelegates] gets them in the language on
  /// screen.
  AndroidAppsLocalizations get androidAppsL10n =>
      Localizations.of<AndroidAppsLocalizations>(
        this,
        AndroidAppsLocalizations,
      ) ??
      lookupAndroidAppsLocalizations(FluffyL10n.current);
}
