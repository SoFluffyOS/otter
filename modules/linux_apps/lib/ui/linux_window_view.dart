import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:wayland_server/wayland_server.dart';

/// What a Linux program draws in its window, one of its pixels to a point.
class LinuxWindowView extends StatefulWidget {
  const LinuxWindowView({super.key, required this.window});

  final LinuxWindow window;

  @override
  State<LinuxWindowView> createState() => _LinuxWindowViewState();
}

class _LinuxWindowViewState extends State<LinuxWindowView> {
  ui.Image? _image;
  int _shown = 0;
  bool _decoding = false;

  @override
  void initState() {
    super.initState();
    widget.window.addListener(_picture);
    _picture();
  }

  @override
  void didUpdateWidget(LinuxWindowView old) {
    super.didUpdateWidget(old);
    if (old.window != widget.window) {
      old.window.removeListener(_picture);
      widget.window.addListener(_picture);
      _picture();
    }
  }

  @override
  void dispose() {
    widget.window.removeListener(_picture);
    _image?.dispose();
    super.dispose();
  }

  /// Turns the newest picture into an image, one at a time: pictures that
  /// arrive meanwhile are skipped for the newest.
  void _picture() {
    final frame = widget.window.frame;
    final count = widget.window.frames;
    if (frame == null || count == _shown || _decoding) {
      return;
    }
    _decoding = true;
    _shown = count;
    ui.decodeImageFromPixels(
      frame.format == WlShmFormat.xrgb8888
          ? opaque(frame.pixels)
          : frame.pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.bgra8888,
      (image) {
        _decoding = false;
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() {
          _image?.dispose();
          _image = image;
        });
        // A picture may have come while this one was made.
        _picture();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return ColoredBox(
      color: const Color(0xff000000),
      child: image == null
          ? const SizedBox.expand()
          : ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: RawImage(
                  image: image,
                  width: image.width.toDouble(),
                  height: image.height.toDouble(),
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
    );
  }
}

/// [pixels] with every alpha byte set, for `xrgb8888`, whose fourth byte
/// is undefined.
Uint8List opaque(Uint8List pixels) {
  final copy = Uint8List.fromList(pixels);
  for (var i = 3; i < copy.length; i += 4) {
    copy[i] = 0xff;
  }
  return copy;
}
