import 'dart:typed_data';

import 'package:fluffy_desktop/fluffy_desktop.dart';

export 'platform_wallpaper_web.dart'
    if (dart.library.io) 'platform_wallpaper_io.dart'
    show loadPlatformWallpaper;

/// Where Otter keeps a picture wallpaper, and how it asks for one.
class PlatformWallpaper {
  const PlatformWallpaper(this.store, {this.choose});

  final WallpaperStore store;

  /// The system's picture picker, where there is one.
  final Future<Uint8List?> Function()? choose;
}
