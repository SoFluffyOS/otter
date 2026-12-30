import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The SVG file at [path], [size] across.
Widget programSvg(
  String path, {
  required double size,
  required ImageErrorWidgetBuilder errorBuilder,
}) => SvgPicture.file(
  File(path),
  width: size,
  height: size,
  errorBuilder: errorBuilder,
);
