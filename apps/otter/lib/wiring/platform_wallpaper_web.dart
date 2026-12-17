import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter/wiring/platform_wallpaper.dart';

/// A browser gives Otter no lasting storage for a picture: it lasts until
/// the page reloads.
PlatformWallpaper loadPlatformWallpaper() =>
    PlatformWallpaper(MemoryWallpaperStore());
