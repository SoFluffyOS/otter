import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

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

/// [bytes] in megabytes, with [l10n]'s language's decimal mark.
String linuxSize(RuntimeLocalizations l10n, int bytes) {
  final mb = bytes / 1e6;
  final number = NumberFormat.decimalPatternDigits(
    locale: l10n.localeName,
    decimalDigits: mb >= 10 ? 0 : 1,
  );
  return l10n.linuxMegabytes(number.format(mb));
}
