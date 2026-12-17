import 'package:flutter/widgets.dart';

/// The arrow the phone's touchpad moves on the monitor.
class MonitorCursor extends StatelessWidget {
  const MonitorCursor({super.key, required this.position});

  /// The tip of the arrow, or null to hide it.
  final Offset? position;

  @override
  Widget build(BuildContext context) {
    final at = position;
    if (at == null) return const SizedBox.shrink();
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: const IgnorePointer(
        child: CustomPaint(size: Size(18, 24), painter: _Arrow()),
      ),
    );
  }
}

class _Arrow extends CustomPainter {
  const _Arrow();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(0, 19)
      ..lineTo(4.6, 14.8)
      ..lineTo(8, 22.5)
      ..lineTo(11.2, 21.1)
      ..lineTo(7.9, 13.6)
      ..lineTo(14, 13.6)
      ..close();
    canvas
      ..drawShadow(path, const Color(0xff000000), 2, false)
      ..drawPath(path, Paint()..color = const Color(0xffffffff))
      ..drawPath(
        path,
        Paint()
          ..color = const Color(0xff111111)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_Arrow oldDelegate) => false;
}
