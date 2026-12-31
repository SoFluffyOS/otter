import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:otter_pictures/otter_pictures.dart';
import 'package:otter_programs/otter_programs.dart';
import 'package:otter_windows_apps/services/windows_window.dart';

/// What a Windows program's window shows, one of its pixels to each of the
/// screen's unless it's enlarged.
class WindowsPictureView extends StatefulWidget {
  const WindowsPictureView({super.key, required this.window});

  final WindowsWindow window;

  @override
  State<WindowsPictureView> createState() => _WindowsPictureViewState();
}

class _WindowsPictureViewState extends State<WindowsPictureView> {
  PictureTexture? _texture;
  ui.Image? _image;
  int _shown = 0;
  bool _decoding = false;

  @override
  void initState() {
    super.initState();
    widget.window
      ..show()
      ..addListener(_next);
    _next();
  }

  @override
  void didUpdateWidget(WindowsPictureView old) {
    super.didUpdateWidget(old);
    if (old.window == widget.window) return;
    old.window
      ..removeListener(_next)
      ..unshow();
    widget.window
      ..show()
      ..addListener(_next);
    _shown = 0;
    _next();
  }

  @override
  void dispose() {
    widget.window
      ..removeListener(_next)
      ..unshow();
    _image?.dispose();
    super.dispose();
  }

  /// Turns the newest picture into an image, one at a time: pictures that
  /// come meanwhile are skipped for the newest.
  void _next() {
    final window = widget.window;
    // Android draws in a texture by itself.
    if (window.texture != _texture) setState(() => _texture = window.texture);
    final picture = window.picture;
    if (picture == null || _decoding || window.pictures == _shown) return;
    _decoding = true;
    _shown = window.pictures;
    ui.decodeImageFromPixels(
      picture.pixels,
      picture.width,
      picture.height,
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
        _next();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final texture = _texture;
    return ClipRect(
      child: texture == null
          ? CustomPaint(
              size: Size.infinite,
              painter: _PicturePainter(_image, ratio, widget.window),
            )
          : CustomSingleChildLayout(
              delegate: _PictureLayout(texture, ratio, widget.window),
              child: Texture(
                textureId: texture.id,
                filterQuality: FilterQuality.medium,
              ),
            ),
    );
  }
}

/// Gives [texture] the size and place of its picture, as
/// [_PicturePainter] does.
class _PictureLayout extends SingleChildLayoutDelegate {
  _PictureLayout(this.texture, this.ratio, this.window)
    : super(relayout: window);

  final PictureTexture texture;
  final double ratio;
  final WindowsWindow window;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(
        Size(texture.width.toDouble(), texture.height.toDouble()) *
            (window.scale / ratio),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      window.origin / ratio;

  @override
  bool shouldRelayout(_PictureLayout old) =>
      old.texture != texture || old.ratio != ratio || old.window != window;
}

/// Paints [image] where the window says. While a window is being sized, its
/// last picture is of another size than the window.
class _PicturePainter extends CustomPainter {
  _PicturePainter(this.image, this.ratio, this.window) : super(repaint: window);

  final ui.Image? image;
  final double ratio;
  final WindowsWindow window;

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image;
    if (image == null) return;
    final whole =
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    final origin = window.origin / ratio;
    canvas
      ..translate(origin.dx, origin.dy)
      ..scale(window.scale / ratio);
    paintSolid(canvas, image, whole, whole);
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.image != image || old.ratio != ratio || old.window != window;
}
