import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/runtime_localizations.dart';

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> runtimeL10nDelegates = [
  FluffyL10n.fallback(RuntimeLocalizations.delegate),
];

extension RuntimeL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [runtimeL10nDelegates] gets them in the language on
  /// screen.
  RuntimeLocalizations get runtimeL10n =>
      Localizations.of<RuntimeLocalizations>(this, RuntimeLocalizations) ??
      _onScreen();
}

/// This module's strings in the language on screen, for code outside a
/// widget, such as a runtime's name or an install's problem.
RuntimeLocalizations runtimeL10n() => _onScreen();

RuntimeLocalizations _onScreen() =>
    lookupRuntimeLocalizations(FluffyL10n.current);
