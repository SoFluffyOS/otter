part of 'compositor.dart';

/// A text field a program is editing, while it wants text from the
/// on-screen keyboard: what kind of text it takes.
class LinuxTextField {
  const LinuxTextField._(this.hint, this.purpose);

  /// What an X program gets: X can't say where text goes, so the whole
  /// window takes the keyboard's keys, without corrections or learning, as
  /// a terminal wants.
  static const keys = LinuxTextField._(
    ZwpTextInputV3ContentHint.sensitiveData,
    ZwpTextInputV3ContentPurpose.normal,
  );

  /// `zwp_text_input_v3` content hints, such as 0x200 for several lines.
  final int hint;

  /// `zwp_text_input_v3` content purpose, such as 6 for an email address.
  final int purpose;

  /// Whether the field takes several lines, so Enter starts a new one.
  bool get multiline => hint & ZwpTextInputV3ContentHint.multiline != 0;

  /// Whether what's typed is hidden, as in a password field.
  bool get hidden =>
      hint & ZwpTextInputV3ContentHint.hiddenText != 0 ||
      purpose == ZwpTextInputV3ContentPurpose.password ||
      purpose == ZwpTextInputV3ContentPurpose.pin;

  /// Whether what's typed is private, so the keyboard shouldn't learn it.
  bool get sensitive =>
      hidden || hint & ZwpTextInputV3ContentHint.sensitiveData != 0;

  /// Whether sentences start with a capital letter.
  bool get capitalized =>
      hint & ZwpTextInputV3ContentHint.autoCapitalization != 0;

  @override
  bool operator ==(Object other) =>
      other is LinuxTextField && other.hint == hint && other.purpose == purpose;

  @override
  int get hashCode => Object.hash(hint, purpose);
}

/// One program's `zwp_text_input_v3`: whether it's on, and for what.
class _TextInput {
  _TextInput(this.manager, this.resource);
  final ZwpTextInputManagerV3 manager;
  final ZwpTextInputV3 resource;

  /// Whether GTK's input method made it, which enables it again when a tap
  /// lands in the field, and not when one lands on a button. That one binds
  /// nothing else through its registry; other toolkits have one for all.
  late final bool tellsTaps = resource.client.resources.every(
    (each) => each == manager || each.registry != manager.registry,
  );

  bool enabled = false, pendingEnabled = false;

  /// Whether the program enabled it again while on, as when a tap landed in
  /// the field: the keyboard finishes the word it's composing.
  bool pendingReset = false;
  int hint = 0, purpose = 0, pendingHint = 0, pendingPurpose = 0;
  CursorText? surrounding, pendingSurrounding;

  /// How many times the program committed, which `done` echoes.
  int commits = 0;

  /// The surface it was told the keyboard is on.
  LinuxSurface? entered;
}

extension on LinuxCompositor {
  List<_TextInput> _textInputsOf(Client client) =>
      _textInputs[client] ?? const [];

  /// The text input editing the surface with the keyboard, if any.
  _TextInput? get _editing {
    final surface = _seat._keyboardOn;
    if (surface == null) return null;
    for (final input in _textInputsOf(surface._resource.client)) {
      if (input.enabled && input.entered == surface) return input;
    }
    return null;
  }

  /// Tells text inputs the keyboard moved from [old] to [now].
  void _textFocus(LinuxSurface? old, LinuxSurface? now) {
    if (old != null && !old._resource.destroyed) {
      for (final input in _textInputsOf(old._resource.client)) {
        if (input.entered == old) {
          input
            ..entered = null
            ..resource.sendLeave(old._resource);
        }
      }
    }
    if (now != null) {
      for (final input in _textInputsOf(now._resource.client)) {
        input
          ..entered = now
          ..resource.sendEnter(now._resource);
      }
    }
    _textFieldChanged();
  }

  /// Gives the focused window the field being edited, and takes it from
  /// the others.
  void _textFieldChanged() {
    final input = _editing;
    final field = input == null
        ? null
        : LinuxTextField._(input.hint, input.purpose);
    for (final window in _windows) {
      // An X window always takes the keyboard's keys.
      if (window.isX) continue;
      final mine = window == _seat._focused ? field : null;
      final text = mine == null ? null : input?.surrounding;
      if (window.textField != mine || window.surroundingText != text) {
        window
          ..textField = mine
          ..tellsTaps = mine != null && input!.tellsTaps
          ..surroundingText = text
          .._changed();
      }
    }
  }
}

class _TextInputManagerHandler extends ZwpTextInputManagerV3Handler {
  _TextInputManagerHandler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void getTextInput(
    ZwpTextInputManagerV3 resource,
    ZwpTextInputV3 id,
    WlSeat seat,
  ) {
    final input = _TextInput(resource, id);
    final list = compositor._textInputs.putIfAbsent(id.client, () => []);
    list.add(input);
    id
      ..handler = _TextInputHandler(compositor, input)
      ..onDestroy(() {
        list.remove(input);
        compositor._textFieldChanged();
      });
    if (compositor._seat._keyboardOn case final surface?
        when surface._resource.client == id.client) {
      input.entered = surface;
      id.sendEnter(surface._resource);
    }
  }
}

class _TextInputHandler extends ZwpTextInputV3Handler {
  _TextInputHandler(this.compositor, this.input);
  final LinuxCompositor compositor;
  final _TextInput input;

  @override
  void enable(ZwpTextInputV3 resource) {
    if (input.enabled) input.pendingReset = true;
    input
      ..pendingEnabled = true
      ..pendingHint = 0
      ..pendingPurpose = 0
      ..pendingSurrounding = null;
  }

  @override
  void setSurroundingText(
    ZwpTextInputV3 resource,
    String text,
    int cursor,
    int anchor,
  ) {
    // Offsets are in bytes of UTF-8.
    input.pendingSurrounding = (text: text, cursor: utf16Offset(text, cursor));
  }

  @override
  void disable(ZwpTextInputV3 resource) => input.pendingEnabled = false;

  @override
  void setContentType(ZwpTextInputV3 resource, int hint, int purpose) {
    input
      ..pendingHint = hint
      ..pendingPurpose = purpose;
  }

  @override
  void commit(ZwpTextInputV3 resource) {
    final reset = input.pendingReset && input.pendingEnabled;
    input.pendingReset = false;
    input
      ..commits += 1
      ..enabled = input.pendingEnabled
      ..hint = input.pendingHint
      ..purpose = input.pendingPurpose
      ..surrounding = input.pendingSurrounding;
    compositor._textFieldChanged();
    if (reset && compositor._editing == input) {
      compositor._seat._focused
        ?..textResets += 1
        .._changed();
    }
  }
}
