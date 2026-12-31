import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/view_models/terminal_view_model.dart';
import 'package:xterm2/core.dart';

/// The keys an on-screen keyboard lacks, in a row under the Terminal: Esc,
/// Tab, a Ctrl that holds for the next key, the arrows, one that has the
/// keyboard type whole words, and one that copies what is selected or, with
/// nothing selected, pastes. The row fits most phones' width; in a narrower
/// window the keys scroll sideways and the last one stays put.
class TerminalKeys extends StatelessWidget {
  const TerminalKeys({
    super.key,
    required this.model,
    required this.finishWord,
    required this.onCopy,
    required this.onPaste,
  });

  final TerminalViewModel model;

  /// Called before a key: sends the word the keyboard still holds back.
  final VoidCallback finishWord;

  /// Null while nothing is selected. It keeps the selection, so a second
  /// tap copies again and never pastes.
  final VoidCallback? onCopy;
  final VoidCallback onPaste;

  static const _padding = 4.0;
  static const _key = 40.0;

  /// How tall the row is.
  static const height = _key + _padding * 2;

  @override
  Widget build(BuildContext context) {
    final l10n = context.runtimeL10n;
    final palette = context.palette;
    // Nested in the window's island, the gap in from its edges.
    final radius = (DesktopLook.of(context).islandRadius - _padding).clamp(
      6.0,
      _key / 2,
    );

    // Null held: a key that doesn't stay down.
    Widget named(
      String name,
      VoidCallback onPressed, {
      bool? held,
      String? label,
    }) => Semantics(
      toggled: held,
      child: DesktopButton(
        semanticLabel: label ?? name,
        onPressed: onPressed,
        width: _key,
        height: _key,
        radius: radius,
        color: held ?? false ? palette.primary : null,
        background: held ?? false ? palette.selected : null,
        // The button already says its name.
        child: ExcludeSemantics(
          child: Text(name, style: const TextStyle(fontSize: 13)),
        ),
      ),
    );
    Widget icon(String label, IconData icon, VoidCallback onPressed) =>
        DesktopIconButton(
          label: label,
          icon: icon,
          size: _key,
          radius: radius,
          onPressed: onPressed,
        );
    VoidCallback press(TerminalKey key) => () {
      finishWord();
      model.press(key);
    };

    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.all(_padding),
        // Laid out as a keyboard is, in any language.
        child: Row(
          textDirection: TextDirection.ltr,
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    named(_escape, press(TerminalKey.escape)),
                    named(_tab, press(TerminalKey.tab)),
                    named(_control, () {
                      finishWord();
                      model.toggleControl();
                    }, held: model.controlHeld),
                    icon(
                      l10n.terminalKeyLeft,
                      LucideIcons.arrowLeft,
                      press(TerminalKey.arrowLeft),
                    ),
                    icon(
                      l10n.terminalKeyUp,
                      LucideIcons.arrowUp,
                      press(TerminalKey.arrowUp),
                    ),
                    icon(
                      l10n.terminalKeyDown,
                      LucideIcons.arrowDown,
                      press(TerminalKey.arrowDown),
                    ),
                    icon(
                      l10n.terminalKeyRight,
                      LucideIcons.arrowRight,
                      press(TerminalKey.arrowRight),
                    ),
                    named(
                      _marked,
                      model.toggleWholeWords,
                      held: model.wholeWords,
                      label: l10n.terminalWholeWords,
                    ),
                  ],
                ),
              ),
            ),
            if (onCopy case final copy?)
              icon(l10n.terminalCopy, LucideIcons.copy, copy)
            else
              icon(l10n.terminalPaste, LucideIcons.clipboardPaste, onPaste),
          ],
        ),
      ),
    );
  }

  // Key names stay as they are on a keyboard.
  static const _escape = 'Esc', _tab = 'Tab', _control = 'Ctrl';

  /// A letter that takes more than one key to type.
  static const _marked = 'ấ';
}
