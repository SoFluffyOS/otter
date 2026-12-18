/// A rectangle in whole points.
typedef Box = ({int x, int y, int width, int height});

/// How a popup asks to be placed, as an `xdg_positioner` describes it:
/// next to [anchorRect] on its parent, at [anchor], growing towards
/// [gravity], moved by the offset, and how it may change to stay on the
/// screen ([adjustment]). Anchor and gravity take `xdg_positioner`'s
/// values: 0 none, 1 top, 2 bottom, 3 left, 4 right, 5 top left,
/// 6 bottom left, 7 top right, 8 bottom right.
class PopupRules {
  int width = 0, height = 0;
  Box anchorRect = (x: 0, y: 0, width: 0, height: 0);
  int anchor = 0, gravity = 0, adjustment = 0;
  int offsetX = 0, offsetY = 0;

  /// Set once the program gave a size and an anchor rectangle.
  bool get complete => width > 0 && height > 0 && anchorRect.width > 0;

  PopupRules copy() => PopupRules()
    ..width = width
    ..height = height
    ..anchorRect = anchorRect
    ..anchor = anchor
    ..gravity = gravity
    ..adjustment = adjustment
    ..offsetX = offsetX
    ..offsetY = offsetY;
}

const _slideX = 1, _slideY = 2, _flipX = 4, _flipY = 8;
const _resizeX = 16, _resizeY = 32;

bool _left(int edge) => edge == 3 || edge == 5 || edge == 6;
bool _right(int edge) => edge == 4 || edge == 7 || edge == 8;
bool _top(int edge) => edge == 1 || edge == 5 || edge == 7;
bool _bottom(int edge) => edge == 2 || edge == 6 || edge == 8;

int _flipH(int edge) => switch (edge) {
  3 => 4,
  4 => 3,
  5 => 7,
  7 => 5,
  6 => 8,
  8 => 6,
  _ => edge,
};

int _flipV(int edge) => switch (edge) {
  1 => 2,
  2 => 1,
  5 => 6,
  6 => 5,
  7 => 8,
  8 => 7,
  _ => edge,
};

/// Where the popup goes, in its parent's window coordinates, kept inside
/// [bounds] (also in those coordinates) as far as its rules allow:
/// flipped first, then slid, then shrunk.
Box placePopup(PopupRules rules, Box bounds) {
  ({int x, int y}) origin(int anchor, int gravity) {
    final rect = rules.anchorRect;
    final ax = _left(anchor)
        ? rect.x
        : _right(anchor)
        ? rect.x + rect.width
        : rect.x + rect.width ~/ 2;
    final ay = _top(anchor)
        ? rect.y
        : _bottom(anchor)
        ? rect.y + rect.height
        : rect.y + rect.height ~/ 2;
    final x = _left(gravity)
        ? ax - rules.width
        : _right(gravity)
        ? ax
        : ax - rules.width ~/ 2;
    final y = _top(gravity)
        ? ay - rules.height
        : _bottom(gravity)
        ? ay
        : ay - rules.height ~/ 2;
    return (x: x + rules.offsetX, y: y + rules.offsetY);
  }

  final start = origin(rules.anchor, rules.gravity);
  var x = start.x, y = start.y;
  var width = rules.width, height = rules.height;
  final left = bounds.x, right = bounds.x + bounds.width;
  final top = bounds.y, bottom = bounds.y + bounds.height;
  bool outX(int at, int size) => at < left || at + size > right;
  bool outY(int at, int size) => at < top || at + size > bottom;
  final adjust = rules.adjustment;

  if (outX(x, width) && adjust & _flipX != 0) {
    final flipped = origin(_flipH(rules.anchor), _flipH(rules.gravity)).x;
    if (!outX(flipped, width)) x = flipped;
  }
  if (outX(x, width) && adjust & _slideX != 0) {
    if (x + width > right) x = right - width;
    if (x < left) x = left;
  }
  if (outX(x, width) && adjust & _resizeX != 0) {
    final from = x < left ? left : x;
    final to = x + width > right ? right : x + width;
    if (to > from) {
      x = from;
      width = to - from;
    }
  }

  if (outY(y, height) && adjust & _flipY != 0) {
    final flipped = origin(_flipV(rules.anchor), _flipV(rules.gravity)).y;
    if (!outY(flipped, height)) y = flipped;
  }
  if (outY(y, height) && adjust & _slideY != 0) {
    if (y + height > bottom) y = bottom - height;
    if (y < top) y = top;
  }
  if (outY(y, height) && adjust & _resizeY != 0) {
    final from = y < top ? top : y;
    final to = y + height > bottom ? bottom : y + height;
    if (to > from) {
      y = from;
      height = to - from;
    }
  }
  return (x: x, y: y, width: width, height: height);
}
