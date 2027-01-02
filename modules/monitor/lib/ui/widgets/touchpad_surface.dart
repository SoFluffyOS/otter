import 'package:flutter/widgets.dart';
import 'package:otter_monitor/services/services.dart';

/// The area of the phone that works as a touchpad. Raw touches go straight
/// to [gestures], so no gesture in the app can claim them first.
class TouchpadSurface extends StatelessWidget {
  const TouchpadSurface({
    super.key,
    required this.gestures,
    required this.child,
    this.onTouch,
    this.dark = false,
  });

  final TouchpadGestures gestures;
  final Widget child;

  /// Whether the screen is dark: then a tap does nothing, and a finger that
  /// slides moves the pointer as always.
  final bool dark;

  /// Called when a finger first lands.
  final VoidCallback? onTouch;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      onTouch?.call();
      gestures.down(e.pointer, e.localPosition, e.timeStamp, clicks: !dark);
    },
    onPointerMove: (e) =>
        gestures.moveTo(e.pointer, e.localPosition, e.timeStamp),
    onPointerUp: (e) => gestures.up(e.pointer, e.timeStamp),
    onPointerCancel: (e) => gestures.cancel(e.pointer),
    child: child,
  );
}
