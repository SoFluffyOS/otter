import 'dart:typed_data';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:otter_android_apps/services/android_apps.dart';

/// The icon of one of the phone's apps, shaped like Otter's own.
class AndroidAppIcon extends StatelessWidget {
  const AndroidAppIcon(this.apps, this.app, {super.key, required this.size});

  final AndroidApps apps;
  final AppId app;
  final double size;

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: apps.icon(app),
    builder: (context, icon) => switch (icon.data) {
      final bytes? => ExcludeSemantics(
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(size * .27),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
        ),
      ),
      null => AppTile(
        LucideIcons.smartphone,
        const Color(0xff3a9b63),
        size: size,
      ),
    },
  );
}
