import 'package:flutter/widgets.dart';

/// A browser has no Linux programs, and flutter_svg has no files there.
Widget programSvg(
  String path, {
  required double size,
  required ImageErrorWidgetBuilder errorBuilder,
}) => SizedBox.square(dimension: size);
