import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter_desktop/services/services.dart';

/// Owns a single Otter desktop, including the store passed at construction.
/// Each launch gets a separate draft. Reopening a saved layout creates fresh
/// surfaces and cannot recover the text of a closed draft.
class DesktopViewModel implements ApplicationProvider {
  DesktopViewModel(this.storage, {FileProvider? documents})
    : documents = documents ?? DocumentLibrary(),
      preferences = DesktopPreferences(
        snapshot: storage.preferences,
        accent: DesktopAccent.mint,
      ) {
    preferences.addListener(_savePreferences);
    controller = DesktopController(this, store: storage);
  }

  static const notes = AppId('notes');
  static const files = AppId('files');
  static const settings = AppId('settings');

  final DesktopStorage storage;
  final DesktopPreferences preferences;
  final FileProvider documents;
  late final DesktopController controller;
  String _initialDraft = '';

  @override
  Iterable<Application> get applications => [
    if (documents.capabilities.contains(Capability.browse))
      const Application(files, 'Files'),
    const Application(notes, 'Notes', multiple: true),
    const Application(settings, 'Settings'),
  ];

  void start() {
    if (preferences.restoreOnStart) {
      controller.restoreLayout();
    }
    if (controller.windows.isNotEmpty) {
      return;
    }

    if (controller.workArea.width >= 840) {
      _initialDraft = 'Welcome to Otter\n\nWrite a note here, or choose Edit a copy in Files to start from a sample. Open a second note with the plus button.\n\nMove a window by its title. Drag to an edge to place it beside another window.\n\nDrafts stay in memory until you close the window or exit Otter.';
    }
    controller.openWorkspace(notes, companion: files);
  }

  void _savePreferences() => storage.savePreferences(preferences);

  void _editCopy(String text) {
    _initialDraft = text;
    controller.open(notes);
  }

  void openSettings() {
    controller.open(settings);
  }

  @override
  Future<WindowSurface> launch(AppId app, WindowId window) async {
    switch (app) {
      case notes:
        final initial = _initialDraft;
        _initialDraft = '';
        return WindowSurface(
          DesktopTextEditor(
            initialText: initial,
            onNew: () => controller.open(notes),
          ),
        );
      case files:
        return WindowSurface(
          DesktopFileBrowser(
            provider: documents,
            rootLabel: 'On this device',
            sourceLabel: 'Bundled samples',
            onCopyToEditor: _editCopy,
          ),
        );
      case settings:
        return WindowSurface(
          DesktopSettings(
            controller: controller,
            preferences: preferences,
            allowStartupRestore: true,
          ),
        );
      default:
        throw UnsupportedError('Unknown application');
    }
  }

  void dispose() {
    controller.dispose();
    preferences.removeListener(_savePreferences);
    preferences.dispose();
    storage.dispose();
  }
}
