import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_monitor/models/monitor_key.dart';

/// Typing from the phone into the monitor's focused field.
///
/// Text goes in through Flutter's own hook for in-app keyboards, beside the
/// system's input method, so a keyboard plugged into the monitor keeps
/// working. Keys become the intents a hardware key would raise, so fields,
/// menus and focus react as they do to a real keyboard.
class RemoteKeyboard extends ChangeNotifier with TextInputControl {
  TextInputClient? _client;
  TextInputConfiguration? _configuration;
  TextEditingValue _value = TextEditingValue.empty;
  bool _installed = false;

  /// Whether a text field on the monitor waits for typing.
  bool get typing => _client != null;

  /// Starts taking typing for the monitor's fields.
  void install() {
    if (_installed) return;
    _installed = true;
    TextInput.setInputControl(this);
  }

  @override
  void attach(TextInputClient client, TextInputConfiguration configuration) {
    _client = client;
    _configuration = configuration;
    notifyListeners();
  }

  @override
  void detach(TextInputClient client) {
    if (_client != client) return;
    _client = null;
    _configuration = null;
    _value = TextEditingValue.empty;
    notifyListeners();
  }

  @override
  void updateConfig(TextInputConfiguration configuration) =>
      _configuration = configuration;

  @override
  void setEditingState(TextEditingValue value) => _value = value;

  /// Removes [deleted] characters before the caret, or the selection and
  /// then one fewer, then types [inserted] there.
  void type({required int deleted, required String inserted}) {
    final client = _client;
    if (client == null) return;
    final value = _value;
    final text = value.text;
    var selection = value.selection;
    if (!selection.isValid) {
      selection = TextSelection.collapsed(offset: text.length);
    }
    var start = selection.start;
    final end = selection.end;
    var left = deleted;
    if (!selection.isCollapsed && left > 0) left--;
    while (left > 0 && start > 0) {
      // One character as the person sees it, surrogate pairs and all.
      final before = text.substring(0, start).characters;
      start -= before.last.length;
      left--;
    }
    final next = text.replaceRange(start, end, inserted);
    final caret = start + inserted.length;
    final updated = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: math.min(caret, next.length)),
    );
    _value = updated;
    client.updateEditingValue(updated);
  }

  /// Does what [key] does on a keyboard, to whatever has focus.
  void press(MonitorKey key) {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return;
    final field = _client != null;
    if (key == MonitorKey.enter && field) {
      _enter();
      return;
    }
    final intent = field ? _fieldIntent(key) : _focusIntent(key);
    if (intent == null) return;
    Actions.maybeInvoke(context, intent);
  }

  void _enter() {
    final configuration = _configuration;
    if (configuration?.inputType == TextInputType.multiline) {
      type(deleted: 0, inserted: '\n');
      return;
    }
    _client?.performAction(configuration?.inputAction ?? TextInputAction.done);
  }

  static Intent? _fieldIntent(MonitorKey key) => switch (key) {
    MonitorKey.backspace => const DeleteCharacterIntent(forward: false),
    MonitorKey.delete => const DeleteCharacterIntent(forward: true),
    MonitorKey.left => const ExtendSelectionByCharacterIntent(
      forward: false,
      collapseSelection: true,
    ),
    MonitorKey.right => const ExtendSelectionByCharacterIntent(
      forward: true,
      collapseSelection: true,
    ),
    MonitorKey.up => const ExtendSelectionVerticallyToAdjacentLineIntent(
      forward: false,
      collapseSelection: true,
    ),
    MonitorKey.down => const ExtendSelectionVerticallyToAdjacentLineIntent(
      forward: true,
      collapseSelection: true,
    ),
    MonitorKey.home => const ExtendSelectionToLineBreakIntent(
      forward: false,
      collapseSelection: true,
    ),
    MonitorKey.end => const ExtendSelectionToLineBreakIntent(
      forward: true,
      collapseSelection: true,
    ),
    MonitorKey.selectAll => const SelectAllTextIntent(
      SelectionChangedCause.keyboard,
    ),
    MonitorKey.copy => CopySelectionTextIntent.copy,
    MonitorKey.cut => const CopySelectionTextIntent.cut(
      SelectionChangedCause.keyboard,
    ),
    MonitorKey.paste => const PasteTextIntent(SelectionChangedCause.keyboard),
    MonitorKey.undo => const UndoTextIntent(SelectionChangedCause.keyboard),
    MonitorKey.redo => const RedoTextIntent(SelectionChangedCause.keyboard),
    MonitorKey.tab => const NextFocusIntent(),
    MonitorKey.shiftTab => const PreviousFocusIntent(),
    MonitorKey.escape => const DismissIntent(),
    MonitorKey.enter => null,
  };

  static Intent? _focusIntent(MonitorKey key) => switch (key) {
    MonitorKey.left => const DirectionalFocusIntent(TraversalDirection.left),
    MonitorKey.right => const DirectionalFocusIntent(TraversalDirection.right),
    MonitorKey.up => const DirectionalFocusIntent(TraversalDirection.up),
    MonitorKey.down => const DirectionalFocusIntent(TraversalDirection.down),
    MonitorKey.tab => const NextFocusIntent(),
    MonitorKey.shiftTab => const PreviousFocusIntent(),
    MonitorKey.escape => const DismissIntent(),
    MonitorKey.enter => const ActivateIntent(),
    _ => null,
  };

  @override
  void dispose() {
    if (_installed) TextInput.restorePlatformInputControl();
    super.dispose();
  }
}
