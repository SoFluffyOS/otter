import 'dart:async';
import 'dart:math' as math;

import 'package:fluffy_window_manager/fluffy_window_manager.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:otter_windows_apps/l10n/l10n.dart';
import 'package:otter_windows_apps/services/key_codes.dart';
import 'package:otter_windows_apps/services/keyboard_room.dart';
import 'package:otter_windows_apps/services/windows_window.dart';
import 'package:otter_windows_apps/ui/touch_pointer.dart';
import 'package:otter_windows_apps/ui/windows_picture.dart';

/// A window of a Windows program, with its mouse, touch and keyboard.
class WindowsWindowView extends StatefulWidget {
  const WindowsWindowView({super.key, required this.window});

  final WindowsWindow window;

  @override
  State<WindowsWindowView> createState() => _WindowsWindowViewState();
}

class _WindowsWindowViewState extends State<WindowsWindowView>
    with TextInputClient {
  final _focus = FocusNode(debugLabel: 'Windows window');
  late final _touch = TouchPointer(
    widget.window,
    onTap: _tapped,
    onHold: () => unawaited(HapticFeedback.mediumImpact()),
  );

  /// Whether the last press was a finger or a pen, which wants the
  /// on-screen keyboard.
  bool _byTouch = false;

  /// Whether the person asked for the on-screen keyboard in the window
  /// menu, for programs that don't say where text goes.
  bool _asked = false;

  /// The on-screen keyboard, while text goes somewhere.
  TextInputConnection? _keyboard;

  /// Puts the keyboard away once text goes nowhere for a moment: a program
  /// that moves its caret takes it away first.
  Timer? _away;

  /// Runs out when the person stops typing for a moment.
  Timer? _paused;

  /// Knows what the keyboard typed before it heard its text was emptied.
  final _emptied = EmptiedText();

  /// What the keyboard believes was typed. Windows doesn't say what text
  /// is there, so it starts empty at each tap.
  TextEditingValue _value = TextEditingValue.empty;

  /// The keys that are down in Windows, by the key pressed for them.
  final _held = <PhysicalKeyboardKey, int>{};

  WindowSurface? _surface;
  List<CaptionButton>? _published;

  WindowsWindow get _window => widget.window;

  @override
  void initState() {
    super.initState();
    _window.addListener(_caretChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ratio = MediaQuery.devicePixelRatioOf(context);
    final surface = WindowSurface.maybeOf(context);
    if (surface == _surface) return;
    _unpublish();
    _surface = surface;
    _publish();
  }

  @override
  void dispose() {
    _window.removeListener(_caretChanged);
    _unpublish();
    _away?.cancel();
    _paused?.cancel();
    _keyboard?.close();
    _touch.dispose();
    _focus.dispose();
    super.dispose();
  }

  // The switch for the on-screen keyboard, in the window menu.

  void _publish() {
    final surface = _surface;
    if (surface == null) return;
    final buttons = _published = [
      CaptionButton(
        icon: LucideIcons.keyboard,
        label: () => windowsAppsL10n().windowsKeyboard,
        onPressed: _switchKeyboard,
        selected: _asked,
        placement: CaptionPlacement.menu,
      ),
    ];
    _later(() => surface.captionButtons.value = buttons);
  }

  void _unpublish() {
    final surface = _surface;
    final mine = _published;
    _published = null;
    if (surface == null || mine == null) return;
    _later(() {
      // Another view of the same surface may have put its own since.
      if (identical(surface.captionButtons.value, mine)) {
        surface.captionButtons.value = const [];
      }
    });
  }

  /// Runs [change] to the title bar now, or after this frame when the tree
  /// is being built.
  static void _later(VoidCallback change) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => change());
    } else {
      change();
    }
  }

  void _switchKeyboard() {
    _asked = !_asked;
    if (_asked) _focus.requestFocus();
    _publish();
    _caretChanged();
  }

  // The on-screen keyboard.

  /// Shows the on-screen keyboard while text goes somewhere, for a person
  /// who uses touch.
  void _caretChanged() {
    final wanted =
        _focus.hasFocus && (_asked || _byTouch && _window.caret != null);
    if (wanted) {
      _away?.cancel();
      _away = null;
      if (_keyboard != null) return;
      _value = TextEditingValue.empty;
      _emptied.forget();
      _keyboard = TextInput.attach(this, _configuration)
        ..setEditingState(_value)
        ..show();
    } else if (_keyboard != null) {
      _away ??= Timer(const Duration(milliseconds: 300), _hideKeyboard);
    }
  }

  void _hideKeyboard() {
    _paused?.cancel();
    _away?.cancel();
    _away = null;
    _keyboard?.close();
    _keyboard = null;
  }

  void _tapped() {
    if (_keyboard == null) return;
    // The caret may be anywhere now. A tap also brings back a keyboard the
    // person put away.
    _startOver();
    _keyboard!.show();
  }

  void _startOver() {
    _paused?.cancel();
    _emptied.emptied(_asTyped(_value));
    _value = TextEditingValue.empty;
    _keyboard?.setEditingState(_value);
  }

  /// Windows doesn't say what a field is for, a password included, so the
  /// keyboard learns nothing from it.
  static const _configuration = TextInputConfiguration(
    inputType: TextInputType.multiline,
    inputAction: TextInputAction.newline,
    enableIMEPersonalizedLearning: false,
  );

  @override
  TextEditingValue get currentTextEditingValue => _value;

  @override
  AutofillScope? get currentAutofillScope => null;

  static CursorText _asTyped(TextEditingValue value) => (
    text: value.text,
    cursor: value.selection.isValid
        ? value.selection.extentOffset.clamp(0, value.text.length)
        : value.text.length,
  );

  /// Types what changed, with the keys a person would press.
  @override
  void updateEditingValue(TextEditingValue value) {
    final now = _asTyped(value);
    final old = _emptied.before(now);
    final edit = textEdit(old ?? _asTyped(_value), now);
    _window
      ..press(windowsBackspace, edit.before.runes.length)
      ..press(windowsDelete, edit.after.runes.length)
      ..type(edit.insert)
      ..press(edit.move < 0 ? windowsLeft : windowsRight, edit.move.abs());
    // Otherwise the keyboard is about to hear that its text is empty.
    if (old == null) _value = value;
    // A long run of finished text starts over, so it doesn't grow. Not in
    // the middle of typing, when letters are on their way.
    _paused?.cancel();
    final composing = value.composing.isValid && !value.composing.isCollapsed;
    if (!composing && _value.text.length > 64) {
      _paused = Timer(const Duration(milliseconds: 400), _startOver);
    }
  }

  @override
  void performAction(TextInputAction action) {
    _window.press(windowsEnter);
    _endWord();
  }

  /// A key that isn't in the keyboard's text went to the program, such as
  /// Enter: what comes next is a new word to the keyboard.
  void _endWord() {
    if (_keyboard != null && _value.text.isNotEmpty) _startOver();
  }

  @override
  void connectionClosed() {
    _keyboard = null;
    if (!_asked) return;
    _asked = false;
    _publish();
  }

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  @override
  void insertTextPlaceholder(Size size) {}

  @override
  void removeTextPlaceholder() {}

  @override
  void showToolbar() {}

  @override
  void didChangeInputControl(
    TextInputControl? oldControl,
    TextInputControl? newControl,
  ) {}

  @override
  void performSelector(String selectorName) {}

  @override
  void insertContent(KeyboardInsertedContent content) {}

  // A keyboard.

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final place = event.physicalKey;
    if (event is KeyUpEvent) {
      final key = _held.remove(place);
      if (key == null) return KeyEventResult.ignored;
      _window.key(key, pressed: false);
      return KeyEventResult.handled;
    }
    final keys = HardwareKeyboard.instance;
    final chord =
        keys.isControlPressed || keys.isAltPressed || keys.isMetaPressed;
    final character = chord ? null : _printable(event.character);
    final key =
        windowsKeyCode(place.usbHidUsage) ??
        // An on-screen keyboard's keys have no place on a real one.
        windowsKeyFor(event.logicalKey);
    if (key == null) {
      if (character == null) return KeyEventResult.ignored;
      _window.type(character);
      _endWord();
      return KeyEventResult.handled;
    }
    if (!isModifierKey(event.logicalKey)) _endWord();
    if (key == windowsV && keys.isControlPressed && !keys.isAltPressed) {
      if (event is KeyDownEvent) unawaited(_paste());
      return KeyEventResult.handled;
    }
    _held[place] = key;
    _window.key(
      key,
      pressed: true,
      // Windows' keyboard may have it elsewhere than the person's.
      character: character != null && character.length == 1
          ? character.codeUnitAt(0)
          : 0,
    );
    return KeyEventResult.handled;
  }

  static String? _printable(String? character) =>
      character == null || character.isEmpty || character.codeUnitAt(0) < 0x20
      ? null
      : character;

  /// Presses Ctrl+V once Windows has the device's clipboard. It's read only
  /// now, when the person asks for it.
  Future<void> _paste() async {
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      // Windows pastes what it has.
    }
    if (!mounted) return;
    if (text != null && text.isNotEmpty) _window.offer(text);
    _window
      ..key(windowsControl, pressed: true)
      ..press(windowsV);
    // The person may have let go of Ctrl meanwhile.
    if (!_held.containsValue(windowsControl)) {
      _window.key(windowsControl, pressed: false);
    }
  }

  void _letGo() {
    for (final key in _held.values) {
      _window.key(key, pressed: false);
    }
    _held.clear();
  }

  void _focusChanged(bool focused) {
    if (!focused) _letGo();
    _caretChanged();
  }

  // A mouse, a pen and fingers.

  /// How many of the screen's pixels a point has.
  double _ratio = 1;

  void _point(PointerEvent event, int buttons) {
    final at = _window.toPicture(event.localPosition * _ratio);
    _window.point(
      at.dx.floor(),
      at.dy.floor(),
      buttons,
      moved: event.localDelta * _ratio,
    );
  }

  static bool _isFinger(PointerEvent event) =>
      event.kind == PointerDeviceKind.touch;

  /// The buttons that are down, which the engine numbers as Flutter does.
  static int _buttons(PointerEvent event) =>
      event.buttons &
      (kPrimaryButton |
          kSecondaryButton |
          kMiddleMouseButton |
          kBackMouseButton |
          kForwardMouseButton);

  void _down(PointerDownEvent event) {
    _pressed = event.localPosition.dy;
    _touch.devicePixelRatio = _ratio;
    _byTouch = event.kind != PointerDeviceKind.mouse;
    _focus.requestFocus();
    if (_isFinger(event)) {
      _touch.down(event);
    } else {
      _point(event, _buttons(event));
    }
    _caretChanged();
  }

  void _move(PointerMoveEvent event) =>
      _isFinger(event) ? _touch.move(event) : _point(event, _buttons(event));

  void _up(PointerUpEvent event) =>
      _isFinger(event) ? _touch.up(event) : _point(event, 0);

  void _cancel(PointerCancelEvent event) =>
      _isFinger(event) ? _touch.cancel(event) : _point(event, 0);

  /// What is left of a turn of the wheel too small to send.
  Offset _turned = Offset.zero;

  void _scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // At most a notch at a time: Windows' programs go three lines for each.
    double notch(double by) => (by / 100).clamp(-1.0, 1.0) * 120;
    _turned += Offset(
      notch(event.scrollDelta.dx),
      -notch(event.scrollDelta.dy),
    );
    final x = _turned.dx.truncate(), y = _turned.dy.truncate();
    _turned -= Offset(x.toDouble(), y.toDouble());
    if (y != 0) _window.wheel(y);
    if (x != 0) _window.wheel(x, sideways: true);
  }

  // The room that the on-screen keyboard takes.

  /// Where the last press was, in points from the top of the picture.
  double _pressed = 0;

  /// What stays free between the text cursor and the keyboard, in points.
  static const _margin = 24.0;

  /// How far the picture slides up, so that the place where text goes shows
  /// in the [visible] points of its [height] above the on-screen keyboard.
  double _slide(double visible, double height) {
    final caret = _window.caret;
    final bottom = caret == null
        ? _pressed
        : (caret.bottom * _window.scale + _window.origin.dy) / _ratio;
    return (bottom + _margin - visible).clamp(0, height - visible);
  }

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      // From the history of what was copied.
      PasteTextIntent: CallbackAction<PasteTextIntent>(
        onInvoke: (_) {
          unawaited(_paste());
          return null;
        },
      ),
    },
    child: _focused(),
  );

  Widget _focused() => Focus(
    focusNode: _focus,
    autofocus: true,
    onKeyEvent: _key,
    onFocusChange: _focusChanged,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final visible = constraints.maxHeight;
        final height = onScreenKeyboardUp
            ? math.max(visible, _window.height / _ratio)
            : visible;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: height,
            maxHeight: height,
            child: ListenableBuilder(
              listenable: _window,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, -_slide(visible, height)),
                child: child,
              ),
              child: _program(),
            ),
          ),
        );
      },
    ),
  );

  Widget _program() => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerHover: (event) => _point(event, 0),
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _cancel,
    onPointerSignal: _scroll,
    child: ListenableBuilder(
      listenable: _window,
      builder: (context, child) =>
          MouseRegion(cursor: windowsCursor(_window.pointer), child: child),
      child: WindowsPictureView(window: _window),
    ),
  );
}

/// The pointer for one of Windows' `IDC_` numbers, 0 for none.
MouseCursor windowsCursor(int shape) => switch (shape) {
  0 => SystemMouseCursors.none,
  32513 => SystemMouseCursors.text,
  32514 => SystemMouseCursors.wait,
  32515 => SystemMouseCursors.precise,
  32642 => SystemMouseCursors.resizeUpLeftDownRight,
  32643 => SystemMouseCursors.resizeUpRightDownLeft,
  32644 => SystemMouseCursors.resizeLeftRight,
  32645 => SystemMouseCursors.resizeUpDown,
  32646 => SystemMouseCursors.move,
  32648 => SystemMouseCursors.forbidden,
  32649 => SystemMouseCursors.click,
  32650 => SystemMouseCursors.progress,
  32651 => SystemMouseCursors.help,
  _ => SystemMouseCursors.basic,
};
