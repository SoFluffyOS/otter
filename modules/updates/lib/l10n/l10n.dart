import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/updates_localizations.dart';

export 'generated/updates_localizations.dart' show UpdatesLocalizations;

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> updatesL10nDelegates = [
  FluffyL10n.fallback(UpdatesLocalizations.delegate),
];

/// This module's strings in the language on screen, outside widgets.
UpdatesLocalizations updatesL10n() =>
    lookupUpdatesLocalizations(FluffyL10n.current);

extension UpdatesL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [updatesL10nDelegates] gets them in the language on
  /// screen.
  UpdatesLocalizations get updatesL10n =>
      Localizations.of<UpdatesLocalizations>(this, UpdatesLocalizations) ??
      lookupUpdatesLocalizations(FluffyL10n.current);
}
