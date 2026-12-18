import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/otter_desktop_localizations.dart';

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> otterDesktopL10nDelegates = [
  FluffyL10n.fallback(OtterDesktopLocalizations.delegate),
];

extension OtterDesktopL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [otterDesktopL10nDelegates] gets them in the language on
  /// screen.
  OtterDesktopLocalizations get otterDesktopL10n =>
      Localizations.of<OtterDesktopLocalizations>(
        this,
        OtterDesktopLocalizations,
      ) ??
      _onScreen();
}

/// This module's strings in the language on screen, for code outside a
/// widget, such as a notification or an app's name.
OtterDesktopLocalizations otterDesktopL10n() => _onScreen();

OtterDesktopLocalizations _onScreen() =>
    lookupOtterDesktopLocalizations(FluffyL10n.current);
