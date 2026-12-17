import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';
import 'package:otter/wiring/platform_wallpaper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The picture sits in Otter's own folder, where both the phone's desktop
/// and the monitor's read it.
PlatformWallpaper loadPlatformWallpaper() => PlatformWallpaper(
  FileWallpaperStore(_folder),
  choose: Platform.isAndroid ? _pickOnAndroid : null,
);

Future<File> _folder() async {
  final folder = await getApplicationSupportDirectory();
  return File(p.join(folder.path, 'wallpaper'));
}

const _files = MethodChannel('dev.sofluffy.otter/files');

Future<Uint8List?> _pickOnAndroid() =>
    _files.invokeMethod<Uint8List>('pickPicture');

/// Keeps the wallpaper picture in one file, found when first needed so
/// Otter starts without waiting for it. A new picture replaces the old one
/// whole, so a failed write leaves the old one.
class FileWallpaperStore implements WallpaperStore {
  FileWallpaperStore(this._locate);

  final Future<File> Function() _locate;
  Future<File>? _file;

  Future<File> get file => _file ??= _locate();

  @override
  Future<Uint8List?> read() async {
    try {
      return await (await file).readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(Uint8List bytes) async {
    final target = await file;
    await target.parent.create(recursive: true);
    final next = File('${target.path}.new');
    await next.writeAsBytes(bytes, flush: true);
    await next.rename(target.path);
  }

  @override
  Future<void> delete() async {
    try {
      await (await file).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
