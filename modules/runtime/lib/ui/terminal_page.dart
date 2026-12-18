import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_runtime/view_models/terminal_view_model.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// A terminal: commands typed at the bottom, what they print above.
class TerminalPage extends StatefulWidget {
  const TerminalPage({super.key, required this.model, this.title});

  final TerminalViewModel model;

  /// The window's title, kept to the folder commands run in.
  final ValueNotifier<String>? title;

  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage> {
  final _input = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Terminal command');
  final _scroll = ScrollController();

  TerminalViewModel get model => widget.model;

  static const _mono = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Cascadia Mono', 'Consolas', 'Menlo', 'monospace'],
    fontSize: 13,
    height: 1.35,
  );

  @override
  void initState() {
    super.initState();
    model.addListener(_changed);
    unawaited(model.start());
  }

  void _changed() {
    widget.title?.value = switch (model.folder) {
      final folder? => _shortFolder(folder),
      null => '',
    };
    setState(() {});
    // Follow the output while it comes in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  static String _shortFolder(String folder) {
    final parts = folder.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty);
    return parts.lastOrNull ?? folder;
  }

  void _submit(String text) {
    _input.clear();
    _focus.requestFocus();
    unawaited(model.submit(text));
  }

  void _recall(String? command) {
    if (command == null) return;
    _input.value = TextEditingValue(
      text: command,
      selection: TextSelection.collapsed(offset: command.length),
    );
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        _recall(model.previous());
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        _recall(model.next());
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyC when ctrl && model.running:
        model.stop();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyL when ctrl:
        model.clear();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  void dispose() {
    model.removeListener(_changed);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    if (model.runtime.unavailable case final reason?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            reason,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.secondaryText),
          ),
        ),
      );
    }
    final mono = _mono.copyWith(color: colors.onSurface);
    final start = model.runtime.kind == RuntimeKind.debian
        ? 'its home folder, /root'
        : 'Otter\'s own folder';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: model.entries.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Commands run with ${model.runtime.name}, starting in '
                    '$start. '
                    'Programs that ask for typed input '
                    'aren\'t supported yet.\n\nUp and Down recall earlier '
                    'commands. Ctrl + C stops one, Ctrl + L clears.',
                    style: TextStyle(fontSize: 13, color: colors.secondaryText),
                  ),
                )
              : ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  children: [
                    for (final entry in model.entries)
                      _EntryView(entry: entry, style: mono),
                  ],
                ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.hairline)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Focus(
                  onKeyEvent: _key,
                  child: InputText(
                    controller: _input,
                    focusNode: _focus,
                    hintText: model.running ? 'Running…' : 'Type a command',
                    kind: InputKind.code,
                    textStyle: mono,
                    onSubmitted: _submit,
                    prefix: Padding(
                      padding: const EdgeInsets.only(left: 10, right: 4),
                      child: Text(
                        '\$',
                        style: mono.copyWith(color: colors.primary),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (model.running)
                DesktopIconButton(
                  label: 'Stop (Ctrl+C)',
                  icon: LucideIcons.square,
                  color: colors.error,
                  onPressed: model.stop,
                )
              else
                DesktopIconButton(
                  label: 'Clear (Ctrl+L)',
                  icon: LucideIcons.eraser,
                  color: colors.secondaryText,
                  onPressed: model.entries.isEmpty ? null : model.clear,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EntryView extends StatelessWidget {
  const _EntryView({required this.entry, required this.style});
  final TerminalEntry entry;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final code = entry.exitCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '\$ ',
                  style: TextStyle(color: colors.primary),
                ),
                TextSpan(
                  text: entry.command,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            style: style,
          ),
          if (entry.dropped > 0)
            Text(
              '… ${entry.dropped} earlier lines not kept',
              style: style.copyWith(color: colors.secondaryText),
            ),
          for (final line in entry.lines)
            Text(
              line.text,
              style: line.error ? style.copyWith(color: colors.error) : style,
            ),
          if (code != null && (code != 0 || entry.stopped))
            Text(
              entry.stopped ? 'Stopped' : 'Ended with code $code',
              style: style.copyWith(fontSize: 12, color: colors.secondaryText),
            ),
        ],
      ),
    );
  }
}
