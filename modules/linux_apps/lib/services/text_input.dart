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

/// One program's text input: whether it's on, and for what.
abstract class _TextInput {
  /// The program it belongs to.
  Client get client;

  /// Whether the program says when a tap lands in its field, so that a tap
  /// it says nothing of was on a button, a menu or the like.
  bool get tellsTaps;

  /// Whether the field takes text, and what kind, as the program last said
  /// for good.
  bool get enabled;
  int hint = 0, purpose = 0;
  CursorText? surrounding;

  /// What the program said since, until it's done saying.
  int pendingHint = 0, pendingPurpose = 0;
  CursorText? pendingSurrounding;

  /// The surface it was told the keyboard is on.
  LinuxSurface? entered;

  /// Tells it the keyboard came to [surface].
  void enter(LinuxSurface surface) => entered = surface;

  /// Tells it the keyboard left [surface], which is still there.
  void leave(LinuxSurface surface) => entered = null;

  /// See [LinuxWindow.editText].
  void edit({
    required String before,
    required String after,
    required String commit,
    required String preedit,
  });

  void _say() {
    hint = pendingHint;
    purpose = pendingPurpose;
    surrounding = pendingSurrounding;
  }
}

/// `zwp_text_input_v3`, which most programs use.
class _TextInputV3 extends _TextInput {
  _TextInputV3(this.manager, this.resource);
  final ZwpTextInputManagerV3 manager;
  final ZwpTextInputV3 resource;

  @override
  Client get client => resource.client;

  /// Whether GTK's input method made it, which enables it again when a tap
  /// lands in the field, and not when one lands on a button. That one binds
  /// nothing else through its registry; other toolkits have one for all.
  @override
  late final bool tellsTaps = resource.client.resources.every(
    (each) => each == manager || each.registry != manager.registry,
  );

  @override
  bool enabled = false;
  bool pendingEnabled = false;

  /// Whether the program enabled it again while on, as when a tap landed in
  /// the field: the keyboard finishes the word it's composing.
  bool pendingReset = false;

  /// How many times the program committed, which `done` echoes.
  int commits = 0;

  @override
  void enter(LinuxSurface surface) {
    super.enter(surface);
    resource.sendEnter(surface._resource);
  }

  @override
  void leave(LinuxSurface surface) {
    super.leave(surface);
    resource.sendLeave(surface._resource);
  }

  @override
  void edit({
    required String before,
    required String after,
    required String commit,
    required String preedit,
  }) {
    if (before.isNotEmpty || after.isNotEmpty) {
      // Lengths are in bytes of UTF-8.
      resource.sendDeleteSurroundingText(
        utf8.encode(before).length,
        utf8.encode(after).length,
      );
    }
    if (commit.isNotEmpty) resource.sendCommitString(commit);
    if (preedit.isNotEmpty) {
      final end = utf8.encode(preedit).length;
      resource.sendPreeditString(preedit, end, end);
    }
    resource.sendDone(commits);
  }
}

/// `zwp_text_input_v2`, KDE's: the only one Qt 5 knows, and the one Qt 6
/// takes when there is a choice. Qt asks for the keyboard with it on every
/// tap in a field.
class _TextInputV2 extends _TextInput {
  _TextInputV2(this.resource, this.nextSerial);
  final ZwpTextInputV2 resource;
  final int Function() nextSerial;

  @override
  Client get client => resource.client;

  @override
  bool get tellsTaps => true;

  /// The surfaces it's on for, whether or not they have the keyboard.
  final surfaces = <WlSurface>{};

  @override
  bool get enabled => surfaces.contains(entered?._resource);

  /// Whether the program shows a word Otter sent as still being composed.
  bool _composing = false;

  @override
  void enter(LinuxSurface surface) {
    super.enter(surface);
    resource.sendEnter(nextSerial(), surface._resource);
  }

  @override
  void leave(LinuxSurface surface) {
    super.leave(surface);
    _composing = false;
    resource.sendLeave(nextSerial(), surface._resource);
  }

  @override
  void edit({
    required String before,
    required String after,
    required String commit,
    required String preedit,
  }) {
    final deletes = before.isNotEmpty || after.isNotEmpty;
    if (deletes) {
      // Takes effect with the text that follows, if only an empty one.
      resource.sendDeleteSurroundingText(
        utf8.encode(before).length,
        utf8.encode(after).length,
      );
    }
    if (deletes || commit.isNotEmpty) {
      resource.sendCommitString(commit);
      _composing = false;
    }
    // The cursor is at the word's end unless told otherwise, and the word
    // stays when the field loses the keyboard.
    if (preedit.isNotEmpty || _composing) {
      resource.sendPreeditString(preedit, preedit);
      _composing = preedit.isNotEmpty;
    }
  }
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
        if (input.entered == old) input.leave(old);
      }
    }
    if (now != null) {
      for (final input in _textInputsOf(now._resource.client)) {
        input.enter(now);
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

  /// Keeps [input] until its program lets [resource] go.
  void _addTextInput(_TextInput input, Resource resource) {
    final list = _textInputs.putIfAbsent(input.client, () => []);
    list.add(input);
    resource.onDestroy(() {
      list.remove(input);
      _textFieldChanged();
    });
    if (_seat._keyboardOn case final surface?
        when surface._resource.client == input.client) {
      input.enter(surface);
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
    final input = _TextInputV3(resource, id);
    id.handler = _TextInputHandler(compositor, input);
    compositor._addTextInput(input, id);
  }
}

class _TextInputHandler extends ZwpTextInputV3Handler {
  _TextInputHandler(this.compositor, this.input);
  final LinuxCompositor compositor;
  final _TextInputV3 input;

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
      .._say();
    compositor._textFieldChanged();
    if (reset && compositor._editing == input) {
      compositor._seat._focused
        ?..textResets += 1
        ..textTaps += 1
        .._changed();
    }
  }
}

class _TextInputManagerV2Handler extends ZwpTextInputManagerV2Handler {
  _TextInputManagerV2Handler(this.compositor);
  final LinuxCompositor compositor;

  @override
  void getTextInput(
    ZwpTextInputManagerV2 resource,
    ZwpTextInputV2 id,
    WlSeat seat,
  ) {
    final input = _TextInputV2(id, () => compositor._seat._serial);
    id.handler = _TextInputV2Handler(compositor, input);
    compositor._addTextInput(input, id);
  }
}

class _TextInputV2Handler extends ZwpTextInputV2Handler {
  _TextInputV2Handler(this.compositor, this.input);
  final LinuxCompositor compositor;
  final _TextInputV2 input;

  @override
  void enable(ZwpTextInputV2 resource, WlSurface surface) {
    if (input.surfaces.add(surface)) {
      surface.onDestroy(() => input.surfaces.remove(surface));
    }
    compositor._textFieldChanged();
  }

  @override
  void disable(ZwpTextInputV2 resource, WlSurface surface) {
    input.surfaces.remove(surface);
    compositor._textFieldChanged();
  }

  @override
  void showInputPanel(ZwpTextInputV2 resource) {
    // Qt also asks as a key goes up in a field. Who types on a real
    // keyboard wants no other one.
    if (compositor._editing != input || compositor._seat._typed) return;
    compositor._seat._focused
      ?..textTaps += 1
      .._changed();
  }

  @override
  void setSurroundingText(
    ZwpTextInputV2 resource,
    String text,
    int cursor,
    int anchor,
  ) {
    input.pendingSurrounding = (text: text, cursor: utf16Offset(text, cursor));
  }

  @override
  void setContentType(ZwpTextInputV2 resource, int hint, int purpose) {
    input
      ..pendingHint = hint
      // v3 counts a PIN in between, from the date on.
      ..pendingPurpose = purpose >= ZwpTextInputV2ContentPurpose.date
          ? purpose + 1
          : purpose;
  }

  @override
  void updateState(ZwpTextInputV2 resource, int serial, int reason) {
    input._say();
    compositor._textFieldChanged();
    // The text changed by itself, or another field has the cursor now.
    if (compositor._editing == input &&
        (reason == ZwpTextInputV2UpdateState.reset ||
            reason == ZwpTextInputV2UpdateState.enter)) {
      input._composing = false;
      compositor._seat._focused
        ?..textResets += 1
        .._changed();
    }
  }
}
