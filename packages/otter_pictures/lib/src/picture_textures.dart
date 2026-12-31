import 'package:otter_pictures/src/no_textures.dart'
    if (dart.library.ffi) 'package:otter_pictures/src/native_textures.dart';

/// Makes textures that show pictures from shared memory.
abstract interface class PictureTextures {
  /// This system's, or null where Otter has none: pictures then go through
  /// Dart.
  static final PictureTextures? platform = platformTextures();

  /// Takes hold of the shared memory with this file [descriptor], which its
  /// owner may close right after. Null when it can't be.
  SharedPixels? open(int descriptor);

  /// A texture for pictures of this many pixels, or null when there can't be
  /// one. Unless it's [solid], what's behind it shows through its pictures.
  Future<PictureTexture?> create(int width, int height, {bool solid = true});
}

/// Shared memory with a picture in it.
abstract interface class SharedPixels {
  /// Lets go of it, once what was asked before is done.
  void close();
}

/// A texture for a `Texture` widget, which shows its newest picture.
abstract interface class PictureTexture {
  /// The widget's `textureId`.
  int get id;
  int get width;
  int get height;

  /// Whether nothing shows through it.
  bool get solid;

  /// Told when Android took the picture away, as it may while Otter is out
  /// of sight, and there's room for it again: all of it has to be shown anew.
  void Function()? onEmptied;

  /// Shows the rows from [top] to [bottom] of the picture in [pixels], over
  /// the ones it showed. The picture starts at [offset], and each row
  /// [stride] bytes after the last one. A pixel is blue, green, red and how
  /// solid it is, which the colors are already multiplied by. That last byte
  /// means nothing in a texture that's [solid].
  ///
  /// The memory has to stay as it is until this is done. It's false when the
  /// picture can't be shown this way.
  Future<bool> show(
    SharedPixels pixels, {
    required int offset,
    required int stride,
    required int top,
    required int bottom,
  });

  /// Lets go of it, once what was asked before is done. No widget may show
  /// it any more.
  void dispose();
}
