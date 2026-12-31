import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_monitor/models/models.dart';
import 'package:otter_monitor/services/plugged_keys.dart';

/// Typing from the phone into whatever has focus on the monitor.
///
/// Text goes into a field through Flutter's own hook for in-app keyboards,
/// beside the system's input method, so a keyboard plugged into the monitor
/// keeps working. A program's window has no such field: it gets the keys
/// that an on-screen keyboard would send, each known by what it means and
/// not by a place on a keyboard.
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
    if (client == null) {
      for (var i = 0; i < deleted; i++) {
        _stroke(LogicalKeyboardKey.backspace);
      }
      for (final character in inserted.characters) {
        _stroke(_keyOf(character), character: character);
      }
      return;
    }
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
    final (logical, held) = _keys[key]!;
    // In a field, what goes with Ctrl keeps to its meaning: in a terminal,
    // the keys for Copy would stop the program instead.
    if (!(field && held == LogicalKeyboardKey.controlLeft) &&
        _stroke(logical, held: held)) {
      return;
    }
    final intent = field ? _fieldIntent(key) : _focusIntent(key);
    if (intent == null) return;
    Actions.maybeInvoke(context, intent);
  }

  /// The keys of a real keyboard that are down, by their place.
  final _down = <PhysicalKeyboardKey, LogicalKeyboardKey>{};

  /// A key of a real keyboard plugged into the phone went down or up. It
  /// does here what it does on a keyboard of the monitor's own.
  void change(KeyChanged change) {
    final place =
        PhysicalKeyboardKey.findKeyByCode(change.place) ??
        PhysicalKeyboardKey(change.place);
    final key =
        LogicalKeyboardKey.findKeyByKeyId(change.key) ??
        LogicalKeyboardKey(change.key);
    // Android may have given one of its events to the monitor itself.
    final down = HardwareKeyboard.instance.physicalKeysPressed.contains(place);
    final now = _now();
    if (change.phase == KeyPhase.up) {
      _down.remove(place);
      if (!down) return;
      _dispatch(
        KeyUpEvent(physicalKey: place, logicalKey: key, timeStamp: now),
      );
      return;
    }
    _down[place] = key;
    final event = down
        ? KeyRepeatEvent(
            physicalKey: place,
            logicalKey: key,
            character: change.character,
            timeStamp: now,
          )
        : KeyDownEvent(
            physicalKey: place,
            logicalKey: key,
            character: change.character,
            timeStamp: now,
          );
    if (_dispatch(event) || _client == null) return;
    // Android itself puts text into a field, not Flutter's keys.
    if (typedBy(event) case final text?) {
      type(deleted: 0, inserted: text);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _enter();
    }
  }

  /// Sends [event] the way Flutter sends a real keyboard's: to everyone who
  /// listens to the keyboard, to the desktop's shortcuts, then from the focus
  /// up. Whether anything took it.
  static bool _dispatch(KeyEvent event) {
    final heard = HardwareKeyboard.instance.handleKeyEvent(event);
    // Flutter has no other way to the whole of the focus system yet.
    // ignore: deprecated_member_use
    final handler = ServicesBinding.instance.keyEventManager.keyMessageHandler;
    // ignore: deprecated_member_use
    final taken = handler?.call(KeyMessage([event], null)) ?? false;
    return heard || taken;
  }

  /// Presses and lets go of [key], with [held] down meanwhile, for whatever
  /// has focus. Whether anything took it.
  bool _stroke(
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? held,
    String? character,
  }) {
    if (held != null) _send(held, down: true);
    final taken = _send(key, down: true, character: character);
    _send(key, down: false);
    if (held != null) _send(held, down: false);
    return taken;
  }

  /// Sends one key event the way Flutter does: to everyone who listens to
  /// the keyboard, then from the focus up.
  static bool _send(
    LogicalKeyboardKey key, {
    required bool down,
    String? character,
  }) {
    final place = PhysicalKeyboardKey(_nowhere + (key.keyId & 0xffffffff));
    final now = _now();
    final event = down
        ? KeyDownEvent(
            physicalKey: place,
            logicalKey: key,
            character: character,
            timeStamp: now,
          )
        : KeyUpEvent(physicalKey: place, logicalKey: key, timeStamp: now);
    if (HardwareKeyboard.instance.handleKeyEvent(event)) return true;
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null) return false;
    for (final node in [focus, ...focus.ancestors]) {
      switch (node.onKeyEvent?.call(node, event)) {
        case KeyEventResult.handled:
          return true;
        case KeyEventResult.skipRemainingHandlers:
          return false;
        case KeyEventResult.ignored || null:
      }
    }
    return false;
  }

  static Duration _now() =>
      Duration(milliseconds: DateTime.now().millisecondsSinceEpoch);

  /// Where these keys are, apart from any place on a real keyboard.
  static const _nowhere = 0x070000000000;

  /// The key that types [character]: a letter's is the same for both cases.
  static LogicalKeyboardKey _keyOf(String character) => switch (character) {
    '\n' => LogicalKeyboardKey.enter,
    _ => LogicalKeyboardKey(character.toLowerCase().runes.first),
  };

  static const _keys = <MonitorKey, (LogicalKeyboardKey, LogicalKeyboardKey?)>{
    MonitorKey.enter: (LogicalKeyboardKey.enter, null),
    MonitorKey.backspace: (LogicalKeyboardKey.backspace, null),
    MonitorKey.delete: (LogicalKeyboardKey.delete, null),
    MonitorKey.tab: (LogicalKeyboardKey.tab, null),
    MonitorKey.shiftTab: (LogicalKeyboardKey.tab, LogicalKeyboardKey.shiftLeft),
    MonitorKey.escape: (LogicalKeyboardKey.escape, null),
    MonitorKey.left: (LogicalKeyboardKey.arrowLeft, null),
    MonitorKey.right: (LogicalKeyboardKey.arrowRight, null),
    MonitorKey.up: (LogicalKeyboardKey.arrowUp, null),
    MonitorKey.down: (LogicalKeyboardKey.arrowDown, null),
    MonitorKey.home: (LogicalKeyboardKey.home, null),
    MonitorKey.end: (LogicalKeyboardKey.end, null),
    MonitorKey.selectAll: (
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.controlLeft,
    ),
    MonitorKey.copy: (LogicalKeyboardKey.keyC, LogicalKeyboardKey.controlLeft),
    MonitorKey.cut: (LogicalKeyboardKey.keyX, LogicalKeyboardKey.controlLeft),
    MonitorKey.paste: (LogicalKeyboardKey.keyV, LogicalKeyboardKey.controlLeft),
    MonitorKey.undo: (LogicalKeyboardKey.keyZ, LogicalKeyboardKey.controlLeft),
    MonitorKey.redo: (LogicalKeyboardKey.keyY, LogicalKeyboardKey.controlLeft),
  };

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
    // Nothing holds them on the next screen.
    for (final MapEntry(:key, :value) in _down.entries) {
      final keys = HardwareKeyboard.instance;
      if (!keys.physicalKeysPressed.contains(key)) continue;
      keys.handleKeyEvent(
        KeyUpEvent(physicalKey: key, logicalKey: value, timeStamp: _now()),
      );
    }
    if (_installed) TextInput.restorePlatformInputControl();
    super.dispose();
  }
}
