import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The pointer the phone's touchpad moves on the monitor. Like a mouse's, it
/// has the shape that whatever is under it asks for.
class MonitorCursor extends StatefulWidget {
  const MonitorCursor({super.key, required this.position});

  /// The spot it points at, or null to hide it.
  final Offset? position;

  @override
  State<MonitorCursor> createState() => _MonitorCursorState();
}

class _MonitorCursorState extends State<MonitorCursor> {
  MouseCursor _shape = SystemMouseCursors.basic;
  bool _following = false;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(MonitorCursor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  /// Looks again after each frame, not after each move alone: a program
  /// answers with its pointer a moment after the move. This draws no frame
  /// of its own.
  void _follow() {
    if (_following || widget.position == null) return;
    _following = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _following = false;
      final at = widget.position;
      if (!mounted || at == null) return;
      final shape = _under(at);
      if (shape != _shape) setState(() => _shape = shape);
      _follow();
    });
  }

  /// The shape asked for at [at], found as Flutter does for a mouse.
  MouseCursor _under(Offset at) {
    final hits = HitTestResult();
    RendererBinding.instance.hitTestInView(hits, at, View.of(context).viewId);
    for (final hit in hits.path) {
      if (hit.target
          case MouseTrackerAnnotation(:final cursor, validForMouseTracker: true)
          when cursor != MouseCursor.defer) {
        return cursor;
      }
    }
    return SystemMouseCursors.basic;
  }

  @override
  Widget build(BuildContext context) {
    final at = widget.position;
    final shape = PointerShape.of(_shape);
    if (at == null || shape == null) return const SizedBox.shrink();
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: IgnorePointer(child: CustomPaint(painter: PointerPainter(shape))),
    );
  }
}

/// The shapes the pointer is drawn in.
enum PointerShape {
  arrow,
  hand,
  text,
  cross,
  sizeAcross,
  sizeDown,
  sizeFalling,
  sizeRising,
  move,
  forbidden,
  wait,
  progress;

  /// The shape for [cursor], or null when nothing is to show: a program that
  /// draws a pointer itself asks for none.
  static PointerShape? of(MouseCursor cursor) => switch (cursor) {
    SystemMouseCursors.none => null,
    SystemMouseCursors.click ||
    SystemMouseCursors.grab ||
    SystemMouseCursors.grabbing => hand,
    SystemMouseCursors.text => text,
    SystemMouseCursors.precise || SystemMouseCursors.cell => cross,
    SystemMouseCursors.resizeLeftRight ||
    SystemMouseCursors.resizeLeft ||
    SystemMouseCursors.resizeRight ||
    SystemMouseCursors.resizeColumn => sizeAcross,
    SystemMouseCursors.resizeUpDown ||
    SystemMouseCursors.resizeUp ||
    SystemMouseCursors.resizeDown ||
    SystemMouseCursors.resizeRow => sizeDown,
    SystemMouseCursors.resizeUpLeftDownRight ||
    SystemMouseCursors.resizeUpLeft ||
    SystemMouseCursors.resizeDownRight => sizeFalling,
    SystemMouseCursors.resizeUpRightDownLeft ||
    SystemMouseCursors.resizeUpRight ||
    SystemMouseCursors.resizeDownLeft => sizeRising,
    SystemMouseCursors.move || SystemMouseCursors.allScroll => move,
    SystemMouseCursors.forbidden || SystemMouseCursors.noDrop => forbidden,
    SystemMouseCursors.wait => wait,
    SystemMouseCursors.progress => progress,
    _ => arrow,
  };
}

/// Draws a pointer white with a dark edge, to show on anything. The spot it
/// points at is the origin.
class PointerPainter extends CustomPainter {
  const PointerPainter(this.shape);

  final PointerShape shape;

  static const _white = Color(0xffffffff);
  static const _dark = Color(0xff111111);

  @override
  void paint(Canvas canvas, Size size) {
    switch (shape) {
      case PointerShape.arrow:
        _solid(canvas, _arrow());
      case PointerShape.hand:
        _solid(canvas, _hand());
      case PointerShape.text:
        _lines(
          canvas,
          Path()
            ..moveTo(-3.5, -9)
            ..lineTo(3.5, -9)
            ..moveTo(0, -9)
            ..lineTo(0, 9)
            ..moveTo(-3.5, 9)
            ..lineTo(3.5, 9),
        );
      case PointerShape.cross:
        _lines(
          canvas,
          Path()
            ..moveTo(-9, 0)
            ..lineTo(9, 0)
            ..moveTo(0, -9)
            ..lineTo(0, 9),
        );
      case PointerShape.sizeAcross:
        _solid(canvas, _twoWay(0));
      case PointerShape.sizeDown:
        _solid(canvas, _twoWay(math.pi / 2));
      case PointerShape.sizeFalling:
        _solid(canvas, _twoWay(math.pi / 4));
      case PointerShape.sizeRising:
        _solid(canvas, _twoWay(-math.pi / 4));
      case PointerShape.move:
        _solid(
          canvas,
          Path.combine(PathOperation.union, _twoWay(0), _twoWay(math.pi / 2)),
        );
      case PointerShape.forbidden:
        final across = Offset.fromDirection(math.pi / 4, 7);
        _lines(
          canvas,
          Path()
            ..addOval(Rect.fromCircle(center: Offset.zero, radius: 7))
            ..moveTo(-across.dx, -across.dy)
            ..lineTo(across.dx, across.dy),
        );
      case PointerShape.wait:
        _lines(canvas, _ring(Offset.zero, 7));
      case PointerShape.progress:
        _solid(canvas, _arrow());
        _lines(canvas, _ring(const Offset(18, 7), 4.5));
    }
  }

  static Path _arrow() => Path()
    ..moveTo(0, 0)
    ..lineTo(0, 19)
    ..lineTo(4.6, 14.8)
    ..lineTo(8, 22.5)
    ..lineTo(11.2, 21.1)
    ..lineTo(7.9, 13.6)
    ..lineTo(14, 13.6)
    ..close();

  /// A hand with its first finger up, whose tip is the origin.
  static Path _hand() {
    const round = Radius.circular(2);
    return Path()
      ..moveTo(-2, 2)
      ..arcToPoint(const Offset(2, 2), radius: round)
      ..lineTo(2, 8)
      ..arcToPoint(const Offset(5.5, 8.6), radius: round)
      ..arcToPoint(const Offset(9, 9.4), radius: round)
      ..arcToPoint(const Offset(12.4, 10.8), radius: round)
      ..lineTo(12.4, 15)
      ..cubicTo(12.4, 18, 10.8, 19, 10.8, 22)
      ..lineTo(0.4, 22)
      ..cubicTo(0.4, 19.5, -2.6, 17.6, -6.4, 12.6)
      ..cubicTo(-8, 10.4, -5.4, 8.6, -3.8, 10.2)
      ..lineTo(-2, 12)
      ..close();
  }

  /// An arrow with two heads, turned by [angle] from lying flat.
  static Path _twoWay(double angle) =>
      (Path()
            ..moveTo(-11, 0)
            ..lineTo(-6, -5)
            ..lineTo(-6, -1.5)
            ..lineTo(6, -1.5)
            ..lineTo(6, -5)
            ..lineTo(11, 0)
            ..lineTo(6, 5)
            ..lineTo(6, 1.5)
            ..lineTo(-6, 1.5)
            ..lineTo(-6, 5)
            ..close())
          .transform(Matrix4.rotationZ(angle).storage);

  /// Three quarters of a circle.
  static Path _ring(Offset center, double radius) => Path()
    ..addArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 1.5,
    );

  static void _solid(Canvas canvas, Path path) => canvas
    ..drawShadow(path, const Color(0xff000000), 2, false)
    ..drawPath(path, Paint()..color = _white)
    ..drawPath(path, _stroke(_dark, 1.2));

  static void _lines(Canvas canvas, Path path) => canvas
    ..drawPath(path, _stroke(_dark, 4))
    ..drawPath(path, _stroke(_white, 1.8));

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  bool shouldRepaint(PointerPainter oldDelegate) => oldDelegate.shape != shape;
}
