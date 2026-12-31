import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_programs/otter_programs.dart';

void main() {
  test('a picture is solid whatever its fourth bytes are', () async {
    // Blue, green, red, and a byte that means nothing.
    final pixels = Uint8List.fromList([
      1, 2, 3, 0, 40, 50, 60, 7, //
      255, 255, 255, 0, 200, 100, 0, 255,
    ]);
    final decoded = Completer<Image>();
    decodeImageFromPixels(pixels, 2, 2, PixelFormat.bgra8888, decoded.complete);
    final image = await decoded.future;
    addTearDown(image.dispose);

    // Over something that would show through.
    const all = Rect.fromLTWH(0, 0, 2, 2);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(all, Paint()..color = const Color(0xffff00ff));
    paintSolid(canvas, image, all, all);
    final drawn = recorder.endRecording().toImageSync(2, 2);
    addTearDown(drawn.dispose);

    final bytes = await drawn.toByteData();
    expect(bytes!.buffer.asUint8List(), [
      3, 2, 1, 255, 60, 50, 40, 255, //
      255, 255, 255, 255, 0, 100, 200, 255,
    ]);
  });
}
