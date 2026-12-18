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
    _focus.dispose();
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

  /// Where the window's geometry starts in its pictures.
  Offset get _origin => switch (widget.window.geometry) {
    final g? => Offset(g.x.toDouble(), g.y.toDouble()),
    null => Offset.zero,
  };

  void _move(PointerEvent event) {
    final at = event.localPosition + _origin;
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

  Widget _picturePainted() {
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
                // The shadows the program draws around its window stay
                // outside Otter's.
                child: Transform.translate(
                  offset: -_origin,
                  child: RawImage(
                    image: image,
                    width: image.width.toDouble(),
                    height: image.height.toDouble(),
                    filterQuality: FilterQuality.medium,
                  ),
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
