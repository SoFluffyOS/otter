import 'package:flutter/widgets.dart';

/// Vector version of the launcher mark for the dock and About dialog.
class OtterMark extends StatelessWidget {
  const OtterMark({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _MarkPainter()),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  static const _ink = Color(0xff11233c);
  static const _sea = Color(0xff61d7be);
  static const _cream = Color(0xfffff4db);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 86, size.height / 86);
    final paint = Paint()..color = _ink;
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 86, 86),
        const Radius.circular(24),
      ),
      paint,
    );

    paint.color = _sea;
    canvas.drawCircle(const Offset(23, 28), 10, paint);
    canvas.drawCircle(const Offset(63, 28), 10, paint);
    canvas.drawPath(
      Path()
        ..moveTo(18, 34)
        ..cubicTo(22, 17, 64, 17, 68, 34)
        ..cubicTo(88, 75, -2, 75, 18, 34)
        ..close(),
      paint,
    );
    paint.color = _ink;
    canvas.drawCircle(const Offset(29, 36), 3, paint);
    canvas.drawCircle(const Offset(57, 36), 3, paint);
    canvas.drawPath(
      Path()
        ..moveTo(43, 42)
        ..cubicTo(15, 32, 24, 67, 43, 55)
        ..cubicTo(62, 67, 71, 32, 43, 42)
        ..close(),
      paint..color = _cream,
    );
    canvas.drawPath(
      Path()
        ..moveTo(37, 42)
        ..quadraticBezierTo(43, 39, 49, 42)
        ..quadraticBezierTo(49, 47, 43, 49)
        ..quadraticBezierTo(37, 47, 37, 42),
      paint..color = _ink,
    );
    paint
      ..strokeWidth = 2.2
      ..strokeCap = .round;
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(43 + 31 * side, 45),
        Offset(43 + 15 * side, 47),
        paint,
      );
      canvas.drawLine(
        Offset(43 + 28 * side, 56),
        Offset(43 + 15 * side, 52),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
