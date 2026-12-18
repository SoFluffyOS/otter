import 'package:fluffy_l10n/fluffy_l10n.dart';
import 'package:flutter/widgets.dart';

import 'generated/monitor_localizations.dart';

/// The delegates the app registers for this module's strings, beside the
/// desktop's own.
final List<LocalizationsDelegate<Object?>> monitorL10nDelegates = [
  FluffyL10n.fallback(MonitorLocalizations.delegate),
];

extension MonitorL10nContext on BuildContext {
  /// This module's strings in the app's language. A host that hasn't
  /// registered [monitorL10nDelegates] gets them in the language on
  /// screen.
  MonitorLocalizations get monitorL10n =>
      Localizations.of<MonitorLocalizations>(this, MonitorLocalizations) ??
      _onScreen();
}

/// This module's strings in the language on screen, for code outside a
/// widget, such as a Settings row.
MonitorLocalizations monitorL10n() => _onScreen();

MonitorLocalizations _onScreen() =>
    lookupMonitorLocalizations(FluffyL10n.current);
