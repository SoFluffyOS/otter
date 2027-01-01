import 'text_edit.dart';

/// Tells what an on-screen keyboard typed before it heard that Otter emptied
/// its text, which still has the old text in it.
class EmptiedText {
  CursorText? _old;
  final _since = Stopwatch();

  /// How much of the old text shows that the keyboard still has it: more
  /// than it types at once.
  static const _known = 32;

  /// How soon after even a short old text shows it: nobody types a word
  /// again in that time.
  static const _soon = Duration(milliseconds: 100);

  /// The keyboard's text, until now [old], was emptied.
  void emptied(CursorText old) {
    _old = old;
    _since
      ..reset()
      ..start();
  }

  /// The keyboard starts with a new text.
  void forget() => _old = null;

  /// The text [now] came from, or null when it came from the emptied one.
  CursorText? before(CursorText now) {
    final old = _old;
    _old = null;
    if (old == null || old.text.isEmpty) return null;
    final long =
        now.text.length >= _known &&
        old.text.startsWith(now.text.substring(0, _known));
    final soon =
        _since.elapsed < _soon &&
        now.text.length > old.text.length &&
        now.text.startsWith(old.text);
    if (!long && !soon) return null;
    _old = now;
    return old;
  }
}
