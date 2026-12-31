import 'dart:ui';

/// Paints [source] of [image] over [target] as if every pixel were solid.
///
/// Programs leave the fourth byte of a pixel undefined. Setting it for a
/// whole picture takes longer than anything else done to the picture, so the
/// graphics chip makes up for it: over black, adding the picture gives its
/// own colours, and nothing shows through.
void paintSolid(Canvas canvas, Image image, Rect source, Rect target) {
  canvas
    ..drawRect(
      target,
      Paint()
        ..color = const Color(0xff000000)
        ..isAntiAlias = false,
    )
    ..drawImageRect(
      image,
      source,
      target,
      Paint()
        ..blendMode = BlendMode.plus
        ..filterQuality = FilterQuality.medium
        ..isAntiAlias = false,
    );
}
