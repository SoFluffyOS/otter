/// Tells of a new version of Otter, and installs it where Otter can.
library;

export 'l10n/l10n.dart'
    show UpdatesL10nContext, updatesL10n, updatesL10nDelegates;
export 'models/release.dart';
export 'models/version.dart';
export 'services/release_feed.dart';
export 'services/update_installer.dart';
export 'services/update_preferences.dart';
export 'ui/release_notes.dart';
export 'ui/updates_settings_section.dart';
export 'view_models/updates_view_model.dart';
