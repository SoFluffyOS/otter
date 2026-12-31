/// Textures for tests, which show nothing.
library;

import 'dart:async';

import 'package:otter_pictures/otter_pictures.dart';

/// Textures that note what they're told to show.
class FakeTextures implements PictureTextures {
  /// The descriptors that weren't let go of.
  final held = <int>{};
  final made = <FakeTexture>[];

  /// Shows nothing until it completes.
  Completer<void>? busy;

  /// Whether showing fails from now on.
  bool broken = false;

  /// Whether there are no textures.
  bool none = false;

  @override
  SharedPixels? open(int descriptor) {
    held.add(descriptor);
    return FakePixels(this, descriptor);
  }

  @override
  Future<PictureTexture?> create(
    int width,
    int height, {
    bool solid = true,
  }) async {
    if (none) return null;
    final texture = FakeTexture(this, made.length + 1, width, height, solid);
    made.add(texture);
    return texture;
  }
}

class FakePixels implements SharedPixels {
  FakePixels(this.owner, this.descriptor);

  final FakeTextures owner;
  final int descriptor;

  @override
  void close() => owner.held.remove(descriptor);
}

class FakeTexture implements PictureTexture {
  FakeTexture(this.owner, this.id, this.width, this.height, this.solid);

  final FakeTextures owner;

  @override
  final int id;
  @override
  final int width;
  @override
  final int height;
  @override
  final bool solid;
  @override
  void Function()? onEmptied;

  /// The descriptor, first and last row of each picture.
  final shown = <(int, int, int)>[];
  bool disposed = false;

  @override
  Future<bool> show(
    SharedPixels pixels, {
    required int offset,
    required int stride,
    required int top,
    required int bottom,
  }) async {
    assert(!disposed);
    shown.add(((pixels as FakePixels).descriptor, top, bottom));
    await owner.busy?.future;
    return !owner.broken;
  }

  @override
  void dispose() {
    assert(!disposed);
    disposed = true;
  }
}
