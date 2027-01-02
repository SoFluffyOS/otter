import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fluffy_desktop/fluffy_desktop.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_linux_apps/l10n/l10n.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:wayland_server/wayland_server.dart';

/// What a Linux program draws in its window, one of its pixels to a point.
class LinuxWindowView extends StatefulWidget {
  const LinuxWindowView({super.key, required this.window});

  final LinuxWindow window;

  @override
  State<LinuxWindowView> createState() => _LinuxWindowViewState();
}

class _LinuxWindowViewState extends State<LinuxWindowView>
    with TextInputClient {
  final _focus = FocusNode(debugLabel: 'Linux window');
  int _buttons = 0;

  /// Whether the last press was a finger or a pen, which wants the
  /// on-screen keyboard. A mouse comes with a keyboard, whose keys reach
  /// the program only while no on-screen keyboard is attached: the phone's
  /// keyboard app sees them first.
  bool _byTouch = false;

  /// Whether the person turned on the on-screen keyboard with the title
  /// bar's switch. An X program can't say where text goes, so a tap in its
  /// window doesn't open the keyboard: a calculator's buttons take taps.
  bool _asked = false;

  /// Whether a tap landed in a field of a program that says so: one on a
  /// button opens no keyboard, though a calculator's field is always on.
  bool _tapped = false;

  /// Runs while a field that went may come back, or another in its place,
  /// with the keyboard still open.
  Timer? _leaving;

  static const _moveOn = Duration(milliseconds: 300);

  /// Runs after a tap while no field was on: one that comes on now is the
  /// tap's doing. Firefox turns a field on only once, after the tap.
  Timer? _answering;

  static const _answer = Duration(seconds: 1);

  /// Whether the finger came down with no menu open. One that closes a
  /// menu brings back the field from before it, which nobody tapped.
  bool _onWindow = false;

  /// The window's surface, which shows the switch in its title bar.
  WindowSurface? _surface;

  /// The buttons this view put in the title bar, last time.
  List<CaptionButton>? _published;

  /// The on-screen keyboard, while the program edits a field.
  TextInputConnection? _keyboard;
  LinuxTextField? _field;

  /// What the keyboard believes the field holds.
  TextEditingValue _value = TextEditingValue.empty;

  /// What the program holds, as far as Otter has told it: the text and
  /// where its cursor is. The word being composed is in it too, since a
  /// program holding it only as a preview has no text for a tap to land in.
  CursorText _told = (text: '', cursor: 0);

  /// Knows what the keyboard typed before it heard its text was emptied.
  final _emptied = EmptiedText();

  /// The program's own account of its text, last time it gave one.
  CursorText? _seen;

  /// How many times the program had asked to finish the word, last look.
  int _resets = 0;

  /// How many taps in its field the program had told of, last look.
  int _taps = 0;

  /// Runs while the program's account may lag behind what Otter sent.
  Timer? _settling;

  static const _settle = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    _resets = widget.window.textResets;
    _taps = widget.window.textTaps;
    widget.window.addListener(_fieldChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final surface = WindowSurface.maybeOf(context);
    if (surface == _surface) return;
    _unpublish();
    _surface = surface;
    _publish();
  }

  /// Whether the window can't say where text goes, so the person opens
  /// the keyboard with the switch.
  bool get _switched => widget.window.textField == LinuxTextField.keys;

  /// Shows the keyboard switch in the title bar while the window takes
  /// keys without saying where text goes.
  void _publish() {
    final surface = _surface;
    if (surface == null) return;
    final buttons = [
      if (_switched)
        CaptionButton(
          icon: LucideIcons.keyboard,
          label: () => linuxAppsL10n().windowKeyboard,
          onPressed: _switchKeyboard,
          selected: _asked,
        ),
    ];
    final last = _published;
    if (last != null &&
        last.length == buttons.length &&
        (buttons.isEmpty || last.single.selected == _asked)) {
      return;
    }
    _published = buttons;
    _later(() => surface.captionButtons.value = buttons);
  }

  void _unpublish() {
    final surface = _surface;
    final mine = _published;
    _published = null;
    if (surface == null || mine == null) return;
    // Another view of the same surface may have put its own since.
    _later(() {
      if (identical(surface.captionButtons.value, mine)) {
        surface.captionButtons.value = const [];
      }
    });
  }

  /// Runs [change] to the title bar now, or after this frame when the
  /// tree is being built.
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
    if (_asked) {
      // Asked for by touch, as on a phone or tablet.
      _byTouch = true;
      _focus.requestFocus();
    }
    _fieldChanged();
    if (_asked) _keyboard?.show();
  }

  @override
  void didUpdateWidget(LinuxWindowView old) {
    super.didUpdateWidget(old);
    if (old.window != widget.window) {
      old.window.removeListener(_fieldChanged);
      widget.window.addListener(_fieldChanged);
      _resets = widget.window.textResets;
      _taps = widget.window.textTaps;
      _tapped = false;
      _fieldChanged();
    }
  }

  /// Opens the on-screen keyboard while the program edits a field in this
  /// window, and closes it after.
  void _fieldChanged() {
    _publish();
    var field = _focus.hasFocus && _byTouch ? widget.window.textField : null;
    if (_switched && !_asked) field = null;
    final reset = widget.window.textResets != _resets;
    _resets = widget.window.textResets;
    final tap = widget.window.textTaps != _taps;
    _taps = widget.window.textTaps;
    _followTaps(field, tap: tap);
    if (widget.window.tellsTaps && !_tapped) field = null;
    if (field == _field && (field == null || _keyboard != null)) {
      if (field == null) return;
      if (reset) _finishWord();
      // Brings back a keyboard the person put away.
      if (tap && _tapped) _keyboard?.show();
      _followProgram();
      return;
    }
    _field = field;
    if (field == null) {
      _settling?.cancel();
      _keyboard?.close();
      _keyboard = null;
      return;
    }
    _keyboard?.close();
    _keyboard = TextInput.attach(this, _configuration(field));
    _take(widget.window.surroundingText);
    _keyboard!.show();
  }

  /// Notes whether a [tap] landed in [field], the one being edited by touch.
  void _followTaps(LinuxTextField? field, {required bool tap}) {
    if (field != null) {
      _leaving?.cancel();
      _leaving = null;
      final answers = _answering?.isActive ?? false;
      _forgetTap();
      if (widget.window.tellsTaps && (tap || answers)) _tapped = true;
    } else if (!_focus.hasFocus || !_byTouch) {
      _tapped = false;
    } else if (_tapped) {
      _leaving ??= Timer(_moveOn, () {
        _leaving = null;
        _tapped = false;
      });
    }
  }

  /// A finger left the window: the program may turn a field on for it.
  void _awaitAnswer() {
    _forgetTap();
    if (!_onWindow || widget.window.textField != null) return;
    _answering = Timer(_answer, _forgetTap);
  }

  void _forgetTap() {
    _answering?.cancel();
    _answering = null;
  }

  /// Gives the keyboard the program's text, or nothing when it has none.
  void _take(CursorText? text) {
    _emptied.forget();
    _seen = text;
    _value = text == null
        ? TextEditingValue.empty
        : TextEditingValue(
            text: text.text,
            selection: TextSelection.collapsed(offset: text.cursor),
          );
    _told = _asTyped(_value);
    _keyboard?.setEditingState(_value);
  }

  /// Takes the program's text when it changed by itself, as when a tap
  /// moved its cursor, once what Otter sent has had time to land.
  void _followProgram() {
    // Checked again when the time is up.
    if (_settling?.isActive ?? false) return;
    final text = widget.window.surroundingText;
    if (text == null) return _startOver();
    if (text == _seen) return;
    _seen = text;
    if (text == _told) return;
    // The program changed its text by itself, as when a tap moved its
    // cursor: the keyboard starts over from the program's text.
    _take(text);
  }

  /// Without the program's text to go by, a long run of finished text starts
  /// over, so it doesn't grow. Not in the middle of typing, when letters are
  /// on their way.
  void _startOver() {
    if (_composing(_value) || _value.text.length <= 64) return;
    _endWord();
  }

  /// A key that isn't in the keyboard's text goes to the program, such as
  /// Enter: what comes next is a new word to the keyboard. A program that
  /// says what text it has says so itself.
  void _endWord() {
    if (_keyboard == null || _value.text.isEmpty) return;
    if (_seen != null || widget.window.surroundingText != null) return;
    final old = _told;
    _take(null);
    _emptied.emptied(old);
  }

  /// Tells the keyboard the word it's composing is done, as the program
  /// asks when a tap moves its cursor.
  void _finishWord() {
    if (!_composing(_value)) return;
    _value = _value.copyWith(composing: TextRange.empty);
    _keyboard?.setEditingState(_value);
  }

  static bool _composing(TextEditingValue value) =>
      value.composing.isValid && !value.composing.isCollapsed;

  /// [value]'s text and cursor.
  static CursorText _asTyped(TextEditingValue value) {
    final cursor = value.selection.isValid
        ? value.selection.extentOffset.clamp(0, value.text.length)
        : value.text.length;
    return (text: value.text, cursor: cursor);
  }

  TextInputConfiguration _configuration(LinuxTextField field) =>
      TextInputConfiguration(
        inputType: field.multiline
            ? TextInputType.multiline
            : switch (field.purpose) {
                ZwpTextInputV3ContentPurpose.digits ||
                ZwpTextInputV3ContentPurpose.number ||
                ZwpTextInputV3ContentPurpose.pin => TextInputType.number,
                ZwpTextInputV3ContentPurpose.phone => TextInputType.phone,
                ZwpTextInputV3ContentPurpose.url => TextInputType.url,
                ZwpTextInputV3ContentPurpose.email =>
                  TextInputType.emailAddress,
                ZwpTextInputV3ContentPurpose.name => TextInputType.name,
                _ => TextInputType.text,
              },
        obscureText: field.hidden,
        autocorrect: !field.sensitive,
        // Only a hidden field goes without: a keyboard told not to suggest
        // also stops putting letters together, as Vietnamese Telex does.
        enableSuggestions: !field.hidden,
        enableIMEPersonalizedLearning: !field.sensitive,
        inputAction: field.multiline
            ? TextInputAction.newline
            : TextInputAction.done,
        textCapitalization: field.capitalized
            ? TextCapitalization.sentences
            : TextCapitalization.none,
      );

  @override
  TextEditingValue get currentTextEditingValue => _value;

  @override
  AutofillScope? get currentAutofillScope => null;

  /// Sends the program what changed: text the keyboard typed, removed or
  /// replaced, and where the cursor went.
  @override
  void updateEditingValue(TextEditingValue value) {
    final now = _asTyped(value);
    final old = _emptied.before(now);
    final edit = textEdit(old ?? _told, now);
    var before = edit.before, after = edit.after, insert = edit.insert;
    // A program that keeps its text to itself, such as a terminal, may not
    // delete text it's asked to, and foot drops text that comes while it
    // says where its cursor is: it gets the keys a person would press.
    if (widget.window.surroundingText == null) {
      _press(_backspace, before.runes.length);
      _press(_delete, after.runes.length);
      before = after = '';
      if (insert.runes.every((each) => linuxKeyFor(each) != null)) {
        widget.window.type(insert);
        insert = '';
      }
    }
    if (before.isNotEmpty || after.isNotEmpty || insert.isNotEmpty) {
      widget.window.editText(before: before, after: after, commit: insert);
    }
    _press(edit.move < 0 ? _left : _right, edit.move.abs());
    // The keyboard is about to hear that its text is empty.
    if (old == null) {
      _told = now;
      _value = value;
    }
    _settling?.cancel();
    _settling = Timer(_settle, _followProgram);
  }

  static const _backspace = 14, _left = 105, _right = 106, _delete = 111;

  /// Presses and lets go of [key] [times] times.
  void _press(int key, int times) {
    for (var i = 0; i < times; i++) {
      widget.window
        ..key(key, pressed: true)
        ..key(key, pressed: false);
    }
  }

  /// Enter, or the keyboard's Done, is the Enter key to the program.
  @override
  void performAction(TextInputAction action) {
    _press(_enter, 1);
    _endWord();
  }

  static const _enter = 28;

  @override
  void connectionClosed() {
    _keyboard = null;
    _field = null;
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

  @override
  void dispose() {
    _settling?.cancel();
    _leaving?.cancel();
    _forgetTap();
    widget.window.removeListener(_fieldChanged);
    _unpublish();
    _keyboard?.close();
    _focus.dispose();
    _pointer.dispose();
    if (widget.window.drag case final drag? when drag.window == widget.window) {
      drag.cancel();
    }
    _dragAt.dispose();
    super.dispose();
  }

  /// Where the window's geometry starts in its pictures.
  Offset get _origin => switch (widget.window.geometry) {
    final g? => Offset(g.x.toDouble(), g.y.toDouble()),
    null => Offset.zero,
  };

  /// How far a window smaller than Otter's sits from its top-left, to be
  /// centred; set at layout.
  Offset _inset = Offset.zero;

  /// How much smaller than its size the window shows, to fit in Otter's;
  /// set at layout.
  double _scale = 1;

  /// Fits a window that keeps its own size in [space]: one too large shows
  /// smaller, and one too small sits in the middle, on each axis.
  void _fit(Size space) {
    final window = widget.window;
    final max = window.maxSize;
    final kept = window.keptSize;
    final geometry = window.geometry;
    final surface = window.surface.size;
    var width = geometry?.width.toDouble() ?? surface?.width;
    var height = geometry?.height.toDouble() ?? surface?.height;
    _scale = 1;
    _inset = Offset.zero;
    if (width == null || height == null || space.isEmpty) return;
    if (kept != null) {
      _scale = math.min(
        1,
        math.min(space.width / width, space.height / height),
      );
      width *= _scale;
      height *= _scale;
    }
    double axis(int limit, double own, double room) =>
        (limit > 0 || kept != null) && own < room
        ? ((room - own) / 2).floorToDouble()
        : 0;
    _inset = Offset(
      axis(max.width, width, space.width),
      axis(max.height, height, space.height),
    );
  }

  /// The fingers sent to the program as touches, by Flutter's pointer.
  final _fingers = <int>{};

  Offset _at(PointerEvent event) => _inProgram(event.localPosition);

  /// Where [at], in this view, is in the program's picture.
  Offset _inProgram(Offset at) => (at - _inset) / _scale + _origin;

  /// What's being dragged with [event]'s pointer, out of this window.
  LinuxDrag? _dragOf(PointerEvent event) {
    final drag = widget.window.drag;
    if (drag == null || drag.window != widget.window) return null;
    final finger = _fingers.contains(event.pointer) ? _finger(event) : null;
    return drag.finger == finger ? drag : null;
  }

  /// The picture of what's being dragged out of this window, over
  /// everything, and where the pointer is there.
  OverlayEntry? _dragIcon;
  final _dragAt = ValueNotifier(Offset.zero);

  /// Moves [drag] to [event]: over whichever program's window is in front
  /// there.
  void _moveDrag(LinuxDrag drag, PointerEvent event) {
    _showDrag(drag, event.position);
    _moveOver(drag, event);
    final at = _at(event);
    drag.follow(at.dx, at.dy);
  }

  void _moveOver(LinuxDrag drag, PointerEvent event) {
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, event.position, event.viewId);
    for (final entry in hit.path) {
      if (entry.target case RenderMetaData(
        metaData: final _LinuxWindowViewState view,
        :final globalToLocal,
      )) {
        final at = view._inProgram(globalToLocal(event.position));
        return drag.move(view.widget.window, at.dx, at.dy);
      }
    }
    drag.move(null, 0, 0);
  }

  /// Files out of Otter's Files that are over the window.
  LinuxDrag? _files;

  /// Files programs know by [paths] are over the window at [at], on the
  /// screen.
  void _filesOver(List<String> paths, Offset at) {
    if (_files?.ended ?? false) _files = null;
    final drag = _files ??= widget.window.dragFiles(paths);
    final box = context.findRenderObject()! as RenderBox;
    final inside = _inProgram(box.globalToLocal(at));
    drag?.move(widget.window, inside.dx, inside.dy);
  }

  void _filesLeft() {
    _files?.cancel();
    _files = null;
  }

  void _filesDropped(List<String> paths, Offset at) {
    _filesOver(paths, at);
    _files?.drop();
    _files = null;
    _surface?.actions?.activate();
    _focus.requestFocus();
  }

  void _showDrag(LinuxDrag drag, Offset position) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final box = overlay.context.findRenderObject()! as RenderBox;
    _dragAt.value = box.globalToLocal(position);
    if (_dragIcon != null) return;
    final entry = _dragIcon = OverlayEntry(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([drag, _dragAt]),
        builder: (context, _) => switch (drag.icon) {
          final icon? when !drag.released => Positioned(
            left: _dragAt.value.dx + drag.iconOffset.x,
            top: _dragAt.value.dy + drag.iconOffset.y,
            child: IgnorePointer(
              child: LinuxSurfaceView(key: ObjectKey(icon), surface: icon),
            ),
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
    overlay.insert(entry);
    void end() {
      if (!drag.ended) return;
      drag.removeListener(end);
      if (_dragIcon == entry) _dragIcon = null;
      entry
        ..remove()
        ..dispose();
    }

    drag.addListener(end);
  }

  /// The pen that is down, by Flutter's pointer: one of [_fingers].
  int? _penDown;

  static bool _isPen(PointerEvent event) => switch (event.kind) {
    PointerDeviceKind.stylus || PointerDeviceKind.invertedStylus => true,
    _ => false,
  };

  LinuxPen _pen(PointerEvent event) {
    final at = _at(event);
    final range = event.pressureMax - event.pressureMin;
    return LinuxPen(
      at.dx,
      at.dy,
      pressure: !event.down
          ? null
          : range > 0
          ? ((event.pressure - event.pressureMin) / range).clamp(0, 1)
          : 1,
      tilt: LinuxPen.tiltOf(event.tilt, event.orientation),
      eraser: event.kind == PointerDeviceKind.invertedStylus,
      lowerButton: event.buttons & kPrimaryStylusButton != 0,
      upperButton: event.buttons & kSecondaryStylusButton != 0,
    );
  }

  /// The id the program knows a finger by.
  static int _finger(PointerEvent event) => event.pointer & 0x7fffffff;

  void _move(PointerEvent event) {
    if (_dragOf(event) case final drag?) return _moveDrag(drag, event);
    if (event.pointer == _penDown ||
        event is PointerHoverEvent && _isPen(event) && widget.window.takesPen) {
      widget.window.penMove(_pen(event));
      return;
    }
    if (_fingers.contains(event.pointer)) {
      final at = _at(event);
      widget.window.touchMove(_finger(event), at.dx, at.dy);
      return;
    }
    final at = _at(event);
    final moved = event.localDelta / _scale;
    widget.window.pointerMove(at.dx, at.dy, dx: moved.dx, dy: moved.dy);
    _pointer.value = event.kind == PointerDeviceKind.mouse
        ? event.localPosition
        : null;
  }

  /// Where the mouse is over the window, for a pointer picture the program
  /// draws; null while it's elsewhere.
  final _pointer = ValueNotifier<Offset?>(null);

  /// Sends the buttons that changed since the last event. A finger counts
  /// as the left button.
  void _buttonsChanged(PointerEvent event) {
    final now = event.kind == PointerDeviceKind.touch && event.down
        ? kPrimaryButton
        : event.buttons;
    for (final (bit, code) in const [
      (kPrimaryButton, linuxLeftButton),
      (kSecondaryButton, linuxRightButton),
      (kMiddleMouseButton, linuxMiddleButton),
      (kBackMouseButton, linuxSideButton),
      (kForwardMouseButton, linuxExtraButton),
    ]) {
      if ((now ^ _buttons) & bit != 0) {
        widget.window.pointerButton(code, pressed: now & bit != 0);
      }
    }
    _buttons = now;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final physical = linuxKeyCode(event.physicalKey.usbHidUsage);
    if (physical != null) {
      _send(event, physical);
      return KeyEventResult.handled;
    }
    // An on-screen keyboard's keys have no place on a real keyboard, so
    // they go by what they mean.
    final logical = event.logicalKey;
    switch (event) {
      case KeyDownEvent():
        final code = _meaningKeys[logical] ?? _characterKey(event);
        if (code == null) {
          final character = event.character;
          if (character == null || character.runes.first < 0x20) {
            return KeyEventResult.ignored;
          }
          if (linuxKeyFor(character.runes.first) == null) {
            // No key types it: the program's field takes it as text.
            widget.window.editText(commit: character);
          } else {
            // One a US keyboard types with Shift, sent without it.
            widget.window.type(character);
          }
          return KeyEventResult.handled;
        }
        _byMeaning[logical] = code;
        _send(event, code);
      case KeyUpEvent():
        final code = _byMeaning.remove(logical);
        if (code == null) return KeyEventResult.ignored;
        _send(event, code);
      case KeyRepeatEvent():
        if (!_byMeaning.containsKey(logical)) return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Keys pressed by what they mean, so letting go releases the same key.
  final _byMeaning = <LogicalKeyboardKey, int>{};

  void _send(KeyEvent event, int code) {
    switch (event) {
      case KeyDownEvent():
        widget.window.key(code, pressed: true);
        if (!isModifierKey(event.logicalKey)) _endWord();
      case KeyUpEvent():
        widget.window.key(code, pressed: false);
      case KeyRepeatEvent():
      // The program repeats held keys itself, at the rate it was told.
    }
  }

  /// The plain key for a key known by its character, or by its label
  /// when Ctrl or Alt leaves it no character, so Ctrl+C from such a
  /// keyboard is Ctrl+C to the program; null for one typed with Shift.
  static int? _characterKey(KeyEvent event) {
    final character = event.character;
    final label = character != null && character.runes.length == 1
        ? character
        : event.logicalKey.keyLabel.toLowerCase();
    if (label.runes.length != 1) return null;
    final typed = linuxKeyFor(label.runes.single);
    return typed == null || typed.shift ? null : typed.code;
  }

  /// Linux key codes for keys an on-screen keyboard sends.
  static final _meaningKeys = {
    LogicalKeyboardKey.escape: 1,
    LogicalKeyboardKey.backspace: _backspace,
    LogicalKeyboardKey.tab: 15,
    LogicalKeyboardKey.enter: 28,
    LogicalKeyboardKey.numpadEnter: 96,
    LogicalKeyboardKey.home: 102,
    LogicalKeyboardKey.arrowUp: 103,
    LogicalKeyboardKey.pageUp: 104,
    LogicalKeyboardKey.arrowLeft: _left,
    LogicalKeyboardKey.arrowRight: _right,
    LogicalKeyboardKey.end: 107,
    LogicalKeyboardKey.arrowDown: 108,
    LogicalKeyboardKey.pageDown: 109,
    LogicalKeyboardKey.delete: _delete,
    // Keyboards with Ctrl and Alt keys, as terminal users install.
    LogicalKeyboardKey.controlLeft: 29,
    LogicalKeyboardKey.controlRight: 97,
    LogicalKeyboardKey.shiftLeft: 42,
    LogicalKeyboardKey.shiftRight: 54,
    LogicalKeyboardKey.altLeft: 56,
    LogicalKeyboardKey.altRight: 100,
    LogicalKeyboardKey.metaLeft: 125,
    LogicalKeyboardKey.metaRight: 126,
  };

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      // From the history of what was copied.
      PasteTextIntent: CallbackAction<PasteTextIntent>(
        onInvoke: (_) {
          unawaited(widget.window.paste());
          return null;
        },
      ),
    },
    child: _focused(),
  );

  Widget _focused() => Focus(
    focusNode: _focus,
    // A window that opens takes the keyboard, as programs expect: some,
    // such as wl-copy, wait for it.
    autofocus: true,
    onKeyEvent: _key,
    onFocusChange: (focused) {
      if (focused) {
        widget.window.focus();
      } else {
        _byMeaning.clear();
        widget.window.letGo();
        // A menu doesn't stay open over a window that lost the keyboard.
        widget.window.dismissPopups();
      }
      _fieldChanged();
    },
    // Tells a drag out of another window what's under it.
    child: MetaData(
      metaData: this,
      child: Listener(
        onPointerHover: _move,
        onPointerDown: (event) {
          final byTouch = switch (event.kind) {
            PointerDeviceKind.touch ||
            PointerDeviceKind.stylus ||
            PointerDeviceKind.invertedStylus => true,
            _ => false,
          };
          if (byTouch != _byTouch) {
            _byTouch = byTouch;
            _fieldChanged();
          }
          _forgetTap();
          _onWindow = byTouch && widget.window.popups.isEmpty;
          _focus.requestFocus();
          // A tap brings back a keyboard the person put away. A program
          // that tells taps does it itself, for one in its field.
          if (_field != null && !widget.window.tellsTaps) _keyboard?.show();
          if (_isPen(event) && widget.window.takesPen) {
            _fingers.add(event.pointer);
            _penDown = event.pointer;
            widget.window.penDown(_finger(event), _pen(event));
            return;
          }
          if (byTouch && widget.window.takesTouch) {
            _fingers.add(event.pointer);
            final at = _at(event);
            widget.window.touchDown(_finger(event), at.dx, at.dy);
            return;
          }
          _move(event);
          _buttonsChanged(event);
        },
        onPointerMove: _move,
        onPointerUp: (event) {
          final pen = event.pointer == _penDown;
          if (pen) _penDown = null;
          if (_dragOf(event) case final drag?) {
            _moveDrag(drag, event);
            drag.drop();
            _fingers.remove(event.pointer);
            _buttons = 0;
            return;
          }
          _awaitAnswer();
          if (_fingers.remove(event.pointer)) {
            if (pen) return widget.window.penUp(_pen(event));
            widget.window.touchUp(_finger(event));
            return;
          }
          _move(event);
          _buttonsChanged(PointerUpEvent(buttons: 0));
        },
        onPointerCancel: (event) {
          final pen = event.pointer == _penDown;
          if (pen) _penDown = null;
          if (_dragOf(event) case final drag?) {
            drag.cancel();
            _fingers.remove(event.pointer);
            _buttons = 0;
            return;
          }
          if (_fingers.remove(event.pointer)) {
            if (pen) return widget.window.penCancel();
            widget.window.touchCancel(_finger(event));
            return;
          }
          _buttonsChanged(PointerCancelEvent(buttons: 0));
        },
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) {
            widget.window.scroll(event.scrollDelta.dx, event.scrollDelta.dy);
          }
        },
        child: ListenableBuilder(
          listenable: widget.window,
          builder: (context, child) {
            final picture = widget.window.cursorPicture;
            return MouseRegion(
              cursor: linuxCursor(widget.window.cursor),
              onExit: (_) {
                _pointer.value = null;
                widget.window.pointerLeave();
              },
              child: Stack(
                children: [
                  child!,
                  if (picture != null)
                    ValueListenableBuilder(
                      valueListenable: _pointer,
                      builder: (context, at, _) => at == null
                          ? const SizedBox.shrink()
                          : Positioned(
                              left: at.dx - picture.x,
                              top: at.dy - picture.y,
                              child: IgnorePointer(
                                child: LinuxSurfaceView(
                                  key: ObjectKey(picture.surface),
                                  surface: picture.surface,
                                ),
                              ),
                            ),
                    ),
                ],
              ),
            );
          },
          child: FileDropArea(
            pathFor: widget.window.pathFor,
            refusal: (context) => context.linuxAppsL10n.filesNotShared,
            onOver: _filesOver,
            onLeave: _filesLeft,
            onDrop: _filesDropped,
            child: _withNotice(_picturePainted()),
          ),
        ),
      ),
    ),
  );

  /// [picture], with a note over it while the program hasn't closed when
  /// asked.
  Widget _withNotice(Widget picture) => ListenableBuilder(
    listenable: widget.window,
    builder: (context, child) => Stack(
      fit: StackFit.expand,
      children: [child!, if (widget.window.stuck) _NotClosing(widget.window)],
    ),
    child: picture,
  );

  Widget _picturePainted() => LayoutBuilder(
    builder: (context, constraints) => ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        // The shadows the program draws around its window stay outside
        // Otter's.
        child: ListenableBuilder(
          listenable: widget.window,
          builder: (context, child) {
            _fit(constraints.biggest);
            final at = _inset - _origin * _scale;
            return Transform(
              transform: Matrix4.translationValues(at.dx, at.dy, 0)
                ..scaleByDouble(_scale, _scale, 1, 1),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  child!,
                  // Menus open over the window, inside it.
                  for (final popup in widget.window.popups)
                    Positioned(
                      left: popup.x,
                      top: popup.y,
                      child: LinuxSurfaceView(
                        key: ObjectKey(popup),
                        surface: popup.surface,
                      ),
                    ),
                ],
              ),
            );
          },
          child: LinuxSurfaceView(surface: widget.window.surface),
        ),
      ),
    ),
  );
}

/// A surface's picture at its size in points, with its subsurfaces below
/// and above it.
class LinuxSurfaceView extends StatefulWidget {
  const LinuxSurfaceView({super.key, required this.surface});

  final LinuxSurface surface;

  @override
  State<LinuxSurfaceView> createState() => _LinuxSurfaceViewState();
}

class _LinuxSurfaceViewState extends State<LinuxSurfaceView> {
  ui.Image? _image;
  int _shown = 0;
  bool _decoding = false;

  /// Whether the fourth bytes of [_image] mean nothing.
  bool _solid = false;

  @override
  void initState() {
    super.initState();
    widget.surface
      ..show()
      ..addListener(_changed);
    _picture();
  }

  @override
  void didUpdateWidget(LinuxSurfaceView old) {
    super.didUpdateWidget(old);
    if (old.surface != widget.surface) {
      old.surface
        ..removeListener(_changed)
        ..unshow();
      widget.surface
        ..show()
        ..addListener(_changed);
      _shown = 0;
      _picture();
    }
  }

  @override
  void dispose() {
    widget.surface
      ..removeListener(_changed)
      ..unshow();
    _image?.dispose();
    super.dispose();
  }

  void _changed() {
    final surface = widget.surface;
    if ((surface.frame == null || surface.texture != null) && _image != null) {
      // The program took the picture away, or a texture has it.
      setState(() {
        _image?.dispose();
        _image = null;
      });
    } else {
      // Subsurfaces may have moved or restacked.
      setState(() {});
    }
    _picture();
  }

  /// Turns the newest picture into an image, one at a time: pictures that
  /// arrive meanwhile are skipped for the newest.
  void _picture() {
    final frame = widget.surface.frame;
    final count = widget.surface.frames;
    final pixels = frame?.pixels;
    if (frame == null || pixels == null || count == _shown || _decoding) {
      return;
    }
    _decoding = true;
    _shown = count;
    ui.decodeImageFromPixels(
      pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.bgra8888,
      (image) {
        _decoding = false;
        if (!mounted ||
            widget.surface.frame == null ||
            widget.surface.texture != null) {
          image.dispose();
          return;
        }
        setState(() {
          _image?.dispose();
          _image = image;
          _solid = frame.format == WlShmFormat.xrgb8888;
        });
        // A picture may have come while this one was made.
        _picture();
      },
    );
  }

  Widget _placed(LinuxSurface surface) => Positioned(
    left: surface.x.toDouble(),
    top: surface.y.toDouble(),
    child: LinuxSurfaceView(key: ObjectKey(surface), surface: surface),
  );

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final surface = widget.surface;
    final size = surface.size;
    final crop = surface.crop;
    final texture = surface.texture;
    final width = size?.width ?? 0, height = size?.height ?? 0;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final below in surface.below) _placed(below),
          if (texture != null && crop != null)
            Positioned(
              left: 0,
              top: 0,
              width: width,
              height: height,
              child: _TexturePart(
                texture,
                Rect.fromLTWH(crop.x, crop.y, crop.width, crop.height),
                Size(width, height),
              ),
            )
          else if (image != null && crop != null)
            Positioned(
              left: 0,
              top: 0,
              width: width,
              height: height,
              child: CustomPaint(
                painter: _PicturePainter(
                  image,
                  Rect.fromLTWH(crop.x, crop.y, crop.width, crop.height),
                  solid: _solid,
                ),
              ),
            ),
          for (final above in surface.above) _placed(above),
        ],
      ),
    );
  }
}

/// Shows [crop] of [texture] over [size].
class _TexturePart extends StatelessWidget {
  const _TexturePart(this.texture, this.crop, this.size);

  final PictureTexture texture;
  final Rect crop;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final across = size.width / crop.width, down = size.height / crop.height;
    return Stack(
      children: [
        Positioned(
          left: -crop.left * across,
          top: -crop.top * down,
          width: texture.width * across,
          height: texture.height * down,
          child: Texture(
            textureId: texture.id,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ],
    );
  }
}

/// Paints [crop] of [image] over the whole canvas.
class _PicturePainter extends CustomPainter {
  _PicturePainter(this.image, this.crop, {required this.solid});
  final ui.Image image;
  final Rect crop;

  /// Whether its fourth bytes mean nothing, and nothing shows through it.
  final bool solid;

  @override
  void paint(Canvas canvas, Size size) {
    final target = Offset.zero & size;
    if (solid) {
      paintSolid(canvas, image, crop, target);
      return;
    }
    canvas.drawImageRect(
      image,
      crop,
      target,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.image != image || old.crop != crop || old.solid != solid;
}

/// Says the program hasn't closed, and how to make it.
class _NotClosing extends StatelessWidget {
  const _NotClosing(this.window);

  final LinuxWindow window;

  @override
  Widget build(BuildContext context) {
    final look = DesktopLook.of(context);
    final palette = context.palette;
    final name = window.title.isNotEmpty
        ? window.title
        : window.appId.isNotEmpty
        ? window.appId
        : 'Linux';
    final gap = look.spacing;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.all(gap),
        child: DecoratedBox(
          decoration: roundedDecoration(
            BorderRadius.circular(math.max(look.islandRadius - gap, 4)),
            color: palette.raised,
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.linuxAppsL10n.windowNotClosing(name),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pointer for a `wp_cursor_shape_device_v1` [shape], or none for
/// [LinuxWindow.noCursor].
MouseCursor linuxCursor(int shape) => switch (shape) {
  LinuxWindow.noCursor || LinuxWindow.pictureCursor => SystemMouseCursors.none,
  WpCursorShapeDeviceV1Shape.contextMenu => SystemMouseCursors.contextMenu,
  WpCursorShapeDeviceV1Shape.help => SystemMouseCursors.help,
  WpCursorShapeDeviceV1Shape.pointer => SystemMouseCursors.click,
  WpCursorShapeDeviceV1Shape.progress => SystemMouseCursors.progress,
  WpCursorShapeDeviceV1Shape.wait => SystemMouseCursors.wait,
  WpCursorShapeDeviceV1Shape.cell => SystemMouseCursors.cell,
  WpCursorShapeDeviceV1Shape.crosshair => SystemMouseCursors.precise,
  WpCursorShapeDeviceV1Shape.text => SystemMouseCursors.text,
  WpCursorShapeDeviceV1Shape.verticalText => SystemMouseCursors.verticalText,
  WpCursorShapeDeviceV1Shape.alias => SystemMouseCursors.alias,
  WpCursorShapeDeviceV1Shape.copy => SystemMouseCursors.copy,
  WpCursorShapeDeviceV1Shape.move ||
  WpCursorShapeDeviceV1Shape.allResize => SystemMouseCursors.move,
  WpCursorShapeDeviceV1Shape.noDrop => SystemMouseCursors.noDrop,
  WpCursorShapeDeviceV1Shape.notAllowed => SystemMouseCursors.forbidden,
  WpCursorShapeDeviceV1Shape.grab => SystemMouseCursors.grab,
  WpCursorShapeDeviceV1Shape.grabbing => SystemMouseCursors.grabbing,
  WpCursorShapeDeviceV1Shape.eResize => SystemMouseCursors.resizeRight,
  WpCursorShapeDeviceV1Shape.nResize => SystemMouseCursors.resizeUp,
  WpCursorShapeDeviceV1Shape.neResize => SystemMouseCursors.resizeUpRight,
  WpCursorShapeDeviceV1Shape.nwResize => SystemMouseCursors.resizeUpLeft,
  WpCursorShapeDeviceV1Shape.sResize => SystemMouseCursors.resizeDown,
  WpCursorShapeDeviceV1Shape.seResize => SystemMouseCursors.resizeDownRight,
  WpCursorShapeDeviceV1Shape.swResize => SystemMouseCursors.resizeDownLeft,
  WpCursorShapeDeviceV1Shape.wResize => SystemMouseCursors.resizeLeft,
  WpCursorShapeDeviceV1Shape.ewResize => SystemMouseCursors.resizeLeftRight,
  WpCursorShapeDeviceV1Shape.nsResize => SystemMouseCursors.resizeUpDown,
  WpCursorShapeDeviceV1Shape.neswResize =>
    SystemMouseCursors.resizeUpRightDownLeft,
  WpCursorShapeDeviceV1Shape.nwseResize =>
    SystemMouseCursors.resizeUpLeftDownRight,
  WpCursorShapeDeviceV1Shape.colResize => SystemMouseCursors.resizeColumn,
  WpCursorShapeDeviceV1Shape.rowResize => SystemMouseCursors.resizeRow,
  WpCursorShapeDeviceV1Shape.allScroll => SystemMouseCursors.allScroll,
  WpCursorShapeDeviceV1Shape.zoomIn => SystemMouseCursors.zoomIn,
  WpCursorShapeDeviceV1Shape.zoomOut => SystemMouseCursors.zoomOut,
  WpCursorShapeDeviceV1Shape.dndAsk => SystemMouseCursors.contextMenu,
  _ => SystemMouseCursors.basic,
};
