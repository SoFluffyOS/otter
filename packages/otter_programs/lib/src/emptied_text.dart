import 'text_edit.dart';

/// Tells what an on-screen keyboard typed before it heard that Otter emptied
/// its text, which still has the old text in it.
class EmptiedText {
  CursorText? _old;

  /// How much of the old text shows that the keyboard still has it: more
  /// than it types at once.
  static const _known = 32;

  /// The keyboard's text, until now [old], was emptied.
  void emptied(CursorText old) => _old = old;

  /// The keyboard starts with a new text.
  void forget() => _old = null;

  /// The text [now] came from, or null when it came from the emptied one.
  CursorText? before(CursorText now) {
    final old = _old;
    _old = null;
    if (old == null || now.text.length < _known) return null;
    if (!old.text.startsWith(now.text.substring(0, _known))) return null;
    _old = now;
    return old;
  }
}
