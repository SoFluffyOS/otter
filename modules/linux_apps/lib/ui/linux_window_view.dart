import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:otter_linux_apps/services/compositor.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:wayland_server/wayland_server.dart';

/// What a Linux program draws in its window, one of its pixels to a point.
class LinuxWindowView extends StatefulWidget {
  const LinuxWindowView({super.key, required this.window});

  final LinuxWindow window;

  @override
  State<LinuxWindowView> createState() => _LinuxWindowViewState();
}

class _LinuxWindowViewState extends State<LinuxWindowView> {
  final _focus = FocusNode(debugLabel: 'Linux window');
  int _buttons = 0;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  /// Where the window's geometry starts in its pictures.
  Offset get _origin => switch (widget.window.geometry) {
    final g? => Offset(g.x.toDouble(), g.y.toDouble()),
    null => Offset.zero,
  };

  /// How far a window smaller than Otter's sits from its top-left, to be
  /// centred; set at layout.
  Offset _inset = Offset.zero;

  /// Centres, on each axis, a window that can't grow to fill [space].
  Offset _centring(Size space) {
    final window = widget.window;
    final max = window.maxSize;
    final geometry = window.geometry;
    final surface = window.surface.size;
    final width = geometry?.width.toDouble() ?? surface?.width;
    final height = geometry?.height.toDouble() ?? surface?.height;
    if (width == null || height == null) return Offset.zero;
    double axis(int limit, double own, double room) =>
        limit > 0 && own < room ? ((room - own) / 2).floorToDouble() : 0;
    return Offset(
      axis(max.width, width, space.width),
      axis(max.height, height, space.height),
    );
  }

  void _move(PointerEvent event) {
    final at = event.localPosition - _inset + _origin;
    widget.window.pointerMove(at.dx, at.dy);
  }

  /// Sends the buttons that changed since the last event. A finger counts
  /// as the left button.
  void _buttonsChanged(PointerEvent event) {
    final now = event.kind == PointerDeviceKind.touch && event.down
        ? kPrimaryButton
        : event.buttons;
    for (final (bit, code) in const [
      (kPrimaryButton, linuxLeftButton),
      (kSecondaryButton, linuxRightButton),
      (kMiddleMouseButton, linuxMiddleButton),
    ]) {
      if ((now ^ _buttons) & bit != 0) {
        widget.window.pointerButton(code, pressed: now & bit != 0);
      }
    }
    _buttons = now;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final code = linuxKeyCode(event.physicalKey.usbHidUsage);
    if (code == null) {
      return KeyEventResult.ignored;
    }
    switch (event) {
      case KeyDownEvent():
        widget.window.key(code, pressed: true);
      case KeyUpEvent():
        widget.window.key(code, pressed: false);
      case KeyRepeatEvent():
      // The program repeats held keys itself, at the rate it was told.
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    onKeyEvent: _key,
    onFocusChange: (focused) {
      if (focused) {
        widget.window.focus();
      } else {
        // A menu doesn't stay open over a window that lost the keyboard.
        widget.window.dismissPopups();
      }
    },
    child: Listener(
      onPointerHover: _move,
      onPointerDown: (event) {
        _focus.requestFocus();
        _move(event);
        _buttonsChanged(event);
      },
      onPointerMove: _move,
      onPointerUp: (event) {
        _move(event);
        _buttonsChanged(PointerUpEvent(buttons: 0));
      },
      onPointerCancel: (_) => _buttonsChanged(PointerCancelEvent(buttons: 0)),
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          widget.window.scroll(event.scrollDelta.dx, event.scrollDelta.dy);
        }
      },
      child: MouseRegion(
        onExit: (_) => widget.window.pointerLeave(),
        child: _picturePainted(),
      ),
    ),
  );

  Widget _picturePainted() => LayoutBuilder(
    builder: (context, constraints) => ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        // The shadows the program draws around its window stay outside
        // Otter's.
        child: ListenableBuilder(
          listenable: widget.window,
          builder: (context, child) => Transform.translate(
            offset: -_origin + (_inset = _centring(constraints.biggest)),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                child!,
                // Menus open over the window, inside it.
                for (final popup in widget.window.popups)
                  Positioned(
                    left: popup.x,
                    top: popup.y,
                    child: LinuxSurfaceView(
                      key: ObjectKey(popup),
                      surface: popup.surface,
                    ),
                  ),
              ],
            ),
          ),
          child: LinuxSurfaceView(surface: widget.window.surface),
        ),
      ),
    ),
  );
}

/// A surface's picture at its size in points, with its subsurfaces below
/// and above it.
class LinuxSurfaceView extends StatefulWidget {
  const LinuxSurfaceView({super.key, required this.surface});

  final LinuxSurface surface;

  @override
  State<LinuxSurfaceView> createState() => _LinuxSurfaceViewState();
}

class _LinuxSurfaceViewState extends State<LinuxSurfaceView> {
  ui.Image? _image;
  int _shown = 0;
  bool _decoding = false;

  @override
  void initState() {
    super.initState();
    widget.surface.addListener(_changed);
    _picture();
  }

  @override
  void didUpdateWidget(LinuxSurfaceView old) {
    super.didUpdateWidget(old);
    if (old.surface != widget.surface) {
      old.surface.removeListener(_changed);
      widget.surface.addListener(_changed);
      _shown = 0;
      _picture();
    }
  }

  @override
  void dispose() {
    widget.surface.removeListener(_changed);
    _image?.dispose();
    super.dispose();
  }

  void _changed() {
    if (widget.surface.frame == null && _image != null) {
      // The program took the picture away.
      setState(() {
        _image?.dispose();
        _image = null;
      });
    } else {
      // Subsurfaces may have moved or restacked.
      setState(() {});
    }
    _picture();
  }

  /// Turns the newest picture into an image, one at a time: pictures that
  /// arrive meanwhile are skipped for the newest.
  void _picture() {
    final frame = widget.surface.frame;
    final count = widget.surface.frames;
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
        if (!mounted || widget.surface.frame == null) {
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

  Widget _placed(LinuxSurface surface) => Positioned(
    left: surface.x.toDouble(),
    top: surface.y.toDouble(),
    child: LinuxSurfaceView(key: ObjectKey(surface), surface: surface),
  );

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final surface = widget.surface;
    final size = surface.size;
    final crop = surface.crop;
    final width = size?.width ?? 0, height = size?.height ?? 0;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final below in surface.below) _placed(below),
          if (image != null && crop != null)
            Positioned(
              left: 0,
              top: 0,
              width: width,
              height: height,
              child: CustomPaint(
                painter: _PicturePainter(
                  image,
                  Rect.fromLTWH(crop.x, crop.y, crop.width, crop.height),
                ),
              ),
            ),
          for (final above in surface.above) _placed(above),
        ],
      ),
    );
  }
}

/// Paints [crop] of [image] over the whole canvas.
class _PicturePainter extends CustomPainter {
  _PicturePainter(this.image, this.crop);
  final ui.Image image;
  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    crop,
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.medium,
  );

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.image != image || old.crop != crop;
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
