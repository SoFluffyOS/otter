/// What typing did to a field: characters removed before the caret, then
/// what came after.
typedef TextEdit = ({int deleted, String inserted});

/// The edit that turns [before] into [after], as Backspace and typing would
/// make it: back to where they first differ, then the rest of [after].
/// Counts characters as the person sees them, so an emoji is one.
TextEdit editBetween(String before, String after) {
  final old = before.runes.toList();
  final next = after.runes.toList();
  var same = 0;
  while (same < old.length && same < next.length && old[same] == next[same]) {
    same++;
  }
  return (
    deleted: old.length - same,
    inserted: String.fromCharCodes(next.skip(same)),
  );
}
