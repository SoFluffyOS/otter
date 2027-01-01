import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:otter_runtime/l10n/l10n.dart';
import 'package:otter_runtime/services/linux_runtime.dart';
import 'package:otter_runtime/services/shell_quote.dart';
import 'package:otter_runtime/ui/terminal_colors.dart';
import 'package:otter_runtime/ui/terminal_keys.dart';
import 'package:otter_runtime/view_models/terminal_view_model.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';
import 'package:xterm2/xterm.dart';

/// A terminal: a shell's screen, and a row of the keys an on-screen keyboard
/// lacks, on touch and wherever such a keyboard is open.
class TerminalPage extends StatefulWidget {
  const TerminalPage({super.key, required this.model, this.title});

  final TerminalViewModel model;

  /// The window's title, kept to the folder the shell is in.
  final ValueNotifier<String>? title;

  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage>
    with WidgetsBindingObserver {
  final _controller = TerminalController();
  final _focus = FocusNode(debugLabel: 'Terminal');
  final _view = GlobalKey<TerminalViewState>();

  /// Whether the on-screen keyboard is open.
  bool _keyboardUp = false;

  TerminalViewModel get model => widget.model;

  static const _style = TerminalStyle(fontSize: 13);

  @override
  void initState() {
    super.initState();
    model.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    // The first layout gives the screen its size, which the shell starts
    // with.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(model.start());
    });
  }

  // The desktop makes room for the keyboard and takes its inset out of
  // MediaQuery, so the view is asked.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keyboardUp = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void didChangeMetrics() {
    final up = View.of(context).viewInsets.bottom > 0;
    if (up != _keyboardUp) setState(() => _keyboardUp = up);
  }

  void _changed() {
    widget.title?.value = model.title;
    setState(() {});
  }

  BufferRange? get _selection =>
      _controller.selectionFor(model.terminal.buffer);

  void _copy({bool keep = false}) {
    final selection = _selection;
    if (selection == null) return;
    final text = model.terminal.buffer.getText(selection, true);
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    if (!keep) _controller.clearSelection();
  }

  /// Sends the word the keyboard still holds back, before anything else.
  void _finishWord() => _view.currentState?.commitComposing();

  Future<void> _paste() async {
    _finishWord();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted || text == null) return;
    model.terminal.paste(text);
    _controller.clearSelection();
  }

  /// Types the paths of files dropped here, as if the person had.
  void _typePaths(List<String> paths) {
    _finishWord();
    final cmd =
        defaultTargetPlatform == TargetPlatform.windows &&
        model.runtime.kind == RuntimeKind.nativeTools;
    model.terminal.paste(
      [for (final path in paths) '${quotePath(path, cmd: cmd)} '].join(),
    );
    _controller.clearSelection();
    WindowSurface.maybeOf(context)?.actions?.activate();
    _focus.requestFocus();
  }

  void _selectAll() {
    final terminal = model.terminal;
    _controller.setSelection(
      terminal.buffer.createAnchor(0, 0),
      terminal.buffer.createAnchor(
        terminal.viewWidth,
        terminal.buffer.height - 1,
      ),
      mode: SelectionMode.line,
    );
  }

  void _menu(Offset position) {
    final l10n = context.runtimeL10n;
    final apple = defaultTargetPlatform == TargetPlatform.macOS;
    String keys(String letter) => apple ? '⌘$letter' : 'Ctrl+Shift+$letter';
    unawaited(
      showDesktopMenu(
        context,
        position: position,
        label: l10n.terminalMenu,
        canRun: () => mounted,
        entries: [
          if (_selection != null)
            MenuEntry(
              label: l10n.terminalCopy,
              shortcut: keys('C'),
              onSelected: _copy,
            ),
          MenuEntry(
            label: l10n.terminalPaste,
            shortcut: keys('V'),
            onSelected: () => unawaited(_paste()),
          ),
          MenuEntry(
            label: l10n.terminalSelectAll,
            shortcut: keys('A'),
            onSelected: _selectAll,
          ),
        ],
      ),
    );
  }

  void _restart() {
    _controller.clearSelection();
    _focus.requestFocus();
    unawaited(model.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    model.removeListener(_changed);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (model.runtime.unavailable case final reason?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            reason,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.secondaryText),
          ),
        ),
      );
    }
    final over =
        model.status == TerminalStatus.ended ||
        model.status == TerminalStatus.failed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          // The window is clear of the screen's edges already.
          child: MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            removeTop: true,
            removeRight: true,
            removeBottom: true,
            child: FileDropArea(
              enabled: !over,
              outlined: true,
              pathFor: model.runtime.pathFor,
              refusal: (context) => context.runtimeL10n.terminalNotShared,
              onDrop: (paths, _) => _typePaths(paths),
              child: TerminalView(
                model.terminal,
                key: _view,
                controller: _controller,
                focusNode: _focus,
                autofocus: true,
                theme: terminalTheme(palette),
                textStyle: _style,
                padding: const EdgeInsets.all(8),
                // The window's own fill shows through, glass and all.
                backgroundOpacity: 0,
                readOnly: over,
                keyboardType: model.wholeWords
                    ? TextInputType.text
                    : TextInputType.visiblePassword,
                // With Ctrl held, the next letter counts by itself.
                enableSuggestions: model.wholeWords && !model.controlHeld,
                keyboardAppearance: palette.isDark
                    ? Brightness.dark
                    : Brightness.light,
                deleteDetection:
                    defaultTargetPlatform == TargetPlatform.android,
                onCopy: (_) async => _copy(),
                onPaste: _paste,
                onSecondaryTapUp: (details, _) => _menu(details.globalPosition),
              ),
            ),
          ),
        ),
        if (over) _Over(model: model, onRestart: _restart),
        if (!over && (context.fluffyDensity.isTouch || _keyboardUp))
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => TerminalKeys(
              model: model,
              finishWord: _finishWord,
              onCopy: _selection == null ? null : () => _copy(keep: true),
              onPaste: () => unawaited(_paste()),
            ),
          ),
      ],
    );
  }
}

/// Says the shell ended or couldn't start, with a way to start it again.
class _Over extends StatelessWidget {
  const _Over({required this.model, required this.onRestart});

  final TerminalViewModel model;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final l10n = context.runtimeL10n;
    final code = model.exitCode ?? 0;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              switch (model.status) {
                TerminalStatus.failed => l10n.terminalFailed(model.failure),
                _ when code == 0 => l10n.terminalEnded,
                _ => l10n.terminalExitCode('$code'),
              },
              style: TextStyle(
                fontSize: 13,
                color: context.palette.secondaryText,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Button(
            label: l10n.terminalRestart,
            variant: ButtonVariant.primary,
            onPressed: onRestart,
          ),
        ],
      ),
    );
  }
}
