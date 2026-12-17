import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/view_models/view_models.dart';

/// An invisible field that brings up the phone's keyboard and sends what is
/// typed to the monitor. Input methods compose here, so Telex, Pinyin and
/// accents work, and the monitor gets each change as it happens.
class KeyboardField extends StatefulWidget {
  const KeyboardField({super.key, required this.touchpad, required this.focus});

  final TouchpadViewModel touchpad;
  final FocusNode focus;

  @override
  State<KeyboardField> createState() => _KeyboardFieldState();
}

class _KeyboardFieldState extends State<KeyboardField> {
  // A mark the keyboard can backspace over when the field looks empty, so a
  // Backspace still reaches the monitor.
  static const _mark = '\u200b';
  final _text = TextEditingController(text: _mark);
  String _sent = '';

  @override
  void initState() {
    super.initState();
    _text.addListener(_changed);
  }

  void _changed() {
    final now = _text.text;
    if (!now.startsWith(_mark)) {
      // The mark went: Backspace on an empty field.
      widget.touchpad.key(MonitorKey.backspace);
      _reset();
      return;
    }
    final typed = now.substring(_mark.length);
    if (typed == _sent) return;
    widget.touchpad.typed(_sent, typed);
    _sent = typed;
    // A long line starts over, without the composing word.
    if (_sent.length > 120 && !_text.value.isComposingRangeValid) _reset();
  }

  void _reset() {
    _sent = '';
    _text.value = const TextEditingValue(
      text: _mark,
      selection: TextSelection.collapsed(offset: _mark.length),
    );
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final control = keyboard.isControlPressed || keyboard.isMetaPressed;
    final key = switch (event.logicalKey) {
      LogicalKeyboardKey.escape => MonitorKey.escape,
      LogicalKeyboardKey.tab when keyboard.isShiftPressed =>
        MonitorKey.shiftTab,
      LogicalKeyboardKey.tab => MonitorKey.tab,
      LogicalKeyboardKey.arrowLeft => MonitorKey.left,
      LogicalKeyboardKey.arrowRight => MonitorKey.right,
      LogicalKeyboardKey.arrowUp => MonitorKey.up,
      LogicalKeyboardKey.arrowDown => MonitorKey.down,
      LogicalKeyboardKey.home => MonitorKey.home,
      LogicalKeyboardKey.end => MonitorKey.end,
      LogicalKeyboardKey.delete => MonitorKey.delete,
      LogicalKeyboardKey.keyA when control => MonitorKey.selectAll,
      LogicalKeyboardKey.keyC when control => MonitorKey.copy,
      LogicalKeyboardKey.keyX when control => MonitorKey.cut,
      LogicalKeyboardKey.keyV when control => MonitorKey.paste,
      LogicalKeyboardKey.keyZ when control && keyboard.isShiftPressed =>
        MonitorKey.redo,
      LogicalKeyboardKey.keyZ when control => MonitorKey.undo,
      LogicalKeyboardKey.keyY when control => MonitorKey.redo,
      _ => null,
    };
    if (key == null) return KeyEventResult.ignored;
    widget.touchpad.key(key);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: _key,
    child: SizedBox(
      width: 1,
      height: 1,
      child: Opacity(
        opacity: 0,
        child: EditableText(
          controller: _text,
          focusNode: widget.focus,
          style: const TextStyle(fontSize: 1),
          cursorColor: const Color(0x00000000),
          backgroundCursorColor: const Color(0x00000000),
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.send,
          // Enter sends Enter and keeps the keyboard up.
          onEditingComplete: () {},
          onSubmitted: (_) {
            widget.touchpad.key(MonitorKey.enter);
            _reset();
          },
        ),
      ),
    ),
  );
}

/// Keys a phone keyboard lacks, for the monitor.
class KeyStrip extends StatelessWidget {
  const KeyStrip({super.key, required this.touchpad});

  final TouchpadViewModel touchpad;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, IconData? icon, MonitorKey key) => DesktopButton(
      onPressed: () => touchpad.key(key),
      tooltip: label,
      semanticLabel: label,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      background: context.palette.titleBar,
      child: Center(
        child: icon == null
            ? Text(label, style: const TextStyle(fontWeight: FontWeight.w600))
            : Icon(icon, size: 18),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        spacing: 6,
        children: [
          key('Esc', null, MonitorKey.escape),
          key('Tab', null, MonitorKey.tab),
          key('Left', LucideIcons.arrowLeft, MonitorKey.left),
          key('Up', LucideIcons.arrowUp, MonitorKey.up),
          key('Down', LucideIcons.arrowDown, MonitorKey.down),
          key('Right', LucideIcons.arrowRight, MonitorKey.right),
          key('Backspace', LucideIcons.delete, MonitorKey.backspace),
          key('Enter', LucideIcons.cornerDownLeft, MonitorKey.enter),
          key('Select all', LucideIcons.textSelect, MonitorKey.selectAll),
          key('Copy', LucideIcons.copy, MonitorKey.copy),
          key('Paste', LucideIcons.clipboardPaste, MonitorKey.paste),
          key('Undo', LucideIcons.undo2, MonitorKey.undo),
        ],
      ),
    );
  }
}
