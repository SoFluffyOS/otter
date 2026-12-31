import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_desktop/l10n/l10n.dart';
import 'package:otter_desktop/services/note_store.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// The editor of a kept [note], with a menu of the last ones.
class NoteEditor extends StatelessWidget {
  const NoteEditor({
    super.key,
    required this.note,
    required this.text,
    required this.store,
    required this.onNew,
    required this.onOpen,
  });

  final KeptNote note;

  /// What it shows first: [note]'s text, or another that isn't written
  /// before the person changes it.
  final String text;
  final NoteStore store;
  final VoidCallback onNew;

  /// Opens the note with this id.
  final ValueChanged<String> onOpen;

  /// How many notes the menu has. Files has them all.
  static const _most = 12;

  List<MenuEntry> _others(BuildContext context) {
    final others = store
        .recent()
        .where((other) => other.id != note.id)
        .take(_most);
    return [
      for (final other in others)
        MenuEntry(label: other.title, onSelected: () => onOpen(other.id)),
      if (others.isEmpty)
        MenuEntry(label: context.otterDesktopL10n.notesNoOther),
    ];
  }

  @override
  Widget build(BuildContext context) => DesktopTextEditor(
    initialText: text,
    onChanged: note.change,
    onNew: onNew,
    actions: (context) => [
      DesktopMenuButton(
        label: context.otterDesktopL10n.notesOpen,
        icon: LucideIcons.files,
        entries: () => _others(context),
      ),
    ],
    status: (context) => ValueListenableBuilder(
      valueListenable: note.kept,
      builder: (context, kept, _) {
        final l10n = context.otterDesktopL10n;
        final colors = context.palette;
        return FluffyTooltip(
          message: kept
              ? l10n.notesSavedHint(store.folder)
              : l10n.notesNotSavedHint,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                kept ? LucideIcons.check : LucideIcons.triangleAlert,
                color: kept ? colors.secondaryText : colors.error,
                size: 15,
              ),
              const SizedBox(width: 5),
              Text(kept ? l10n.notesSaved : l10n.notesNotSaved),
            ],
          ),
        );
      },
    ),
  );
}
