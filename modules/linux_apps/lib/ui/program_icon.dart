import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_linux_apps/ui/program_svg.dart';

/// A Linux program's picture, a PNG or SVG file at [path], as an app icon:
/// on a tile shaped like Otter's own, [size] across.
class ProgramIcon extends StatelessWidget {
  const ProgramIcon(this.path, {super.key, required this.size});

  final String path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final picture = size * .78;
    Widget missing(BuildContext _, Object _, StackTrace? _) =>
        SizedBox.square(dimension: picture);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: roundedDecoration(
          BorderRadius.circular(size * .27),
          color: context.palette.raised,
        ),
        child: path.toLowerCase().endsWith('.svg')
            ? programSvg(path, size: picture, errorBuilder: missing)
            : Image.file(
                File(path),
                width: picture,
                height: picture,
                cacheWidth: (picture * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
                filterQuality: FilterQuality.medium,
                errorBuilder: missing,
              ),
      ),
    );
  }
}
