import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// One heart made of two halves that share a smile, under both your skies.
///
/// Drawn on a 512 square. `tool/make_brand_art.dart` turns it into the app
/// icon, so change it here and run that.
abstract final class Logo {
  static const _night = AppColors.evening;
  static const _day = AppColors.afternoon;

  /// Both skies. Reaches past the square, because Android moves and crops it.
  static void sky(Canvas canvas) {
    const all = Rect.fromLTRB(-140, -140, 652, 652);
    canvas
      ..drawRect(all, Paint()..color = _day)
      ..save()
      ..clipPath(_leftHalf(-140, 652))
      ..drawRect(all, Paint()..color = _night);
    for (final (x, y, r) in const [
      (92.0, 118.0, 17.0),
      (170.0, 62.0, 10.0),
      (66.0, 392.0, 12.0),
      (152.0, 446.0, 8.0),
    ]) {
      canvas.drawPath(
        _star(Offset(x, y), r),
        Paint()..color = const Color(0xFFFFE9A8),
      );
    }
    canvas.restore();
    final cloud = Paint()..color = const Color(0xFFF7FCFF);
    for (final (x, y, k) in const [(392.0, 92.0, 1.0), (404.0, 434.0, 0.8)]) {
      canvas
        ..drawCircle(Offset(x, y), 20 * k, cloud)
        ..drawCircle(Offset(x + 27 * k, y - 11 * k), 27 * k, cloud)
        ..drawCircle(Offset(x + 56 * k, y), 19 * k, cloud)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 18 * k, y - 2 * k, 92 * k, 22 * k),
            Radius.circular(11 * k),
          ),
          cloud,
        );
    }
  }

  static void heart(Canvas canvas) {
    final heart = _heart(256, 264, 326, 298);
    final ink = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(heart, Paint()..color = AppColors.red)
      ..save()
      ..clipPath(heart)
      ..save()
      ..clipPath(_leftHalf(-5, 517))
      ..drawPaint(Paint()..color = AppColors.blush)
      ..restore()
      ..drawPath(
        _seam(-5, 517),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9,
      )
      ..restore()
      ..drawPath(heart, ink..strokeWidth = 18);
    for (final x in const [194.0, 318.0]) {
      canvas
        ..drawCircle(Offset(x, 240), 20, Paint()..color = AppColors.ink)
        ..drawCircle(Offset(x - 6, 233), 7, Paint()..color = Colors.white);
    }
    canvas.drawPath(
      Path()
        ..moveTo(221, 285)
        ..cubicTo(236, 315, 276, 315, 291, 285),
      ink..strokeWidth = 14,
    );
    for (final (x, color) in [
      (161.0, AppColors.red.withValues(alpha: 0.55)),
      (351.0, AppColors.blush.withValues(alpha: 0.85)),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 280), width: 42, height: 25),
        Paint()..color = color,
      );
    }
  }

  static Path _seam(double from, double to) => Path()
    ..moveTo(256, from)
    ..cubicTo(270, 100, 242, 170, 256, 256)
    ..cubicTo(270, 340, 242, 410, 256, to);

  static Path _leftHalf(double from, double to) => _seam(from, to)
    ..lineTo(from, to)
    ..lineTo(from, from)
    ..close();

  static Path _heart(double x, double y, double w, double h) => Path()
    ..moveTo(x, y + h * .5)
    ..cubicTo(
      x - w * .16,
      y + h * .36,
      x - w * .5,
      y + h * .14,
      x - w * .5,
      y - h * .16,
    )
    ..cubicTo(
      x - w * .5,
      y - h * .38,
      x - w * .36,
      y - h * .5,
      x - w * .235,
      y - h * .5,
    )
    ..cubicTo(x - w * .12, y - h * .5, x - w * .04, y - h * .43, x, y - h * .3)
    ..cubicTo(
      x + w * .04,
      y - h * .43,
      x + w * .12,
      y - h * .5,
      x + w * .235,
      y - h * .5,
    )
    ..cubicTo(
      x + w * .36,
      y - h * .5,
      x + w * .5,
      y - h * .38,
      x + w * .5,
      y - h * .16,
    )
    ..cubicTo(x + w * .5, y + h * .14, x + w * .16, y + h * .36, x, y + h * .5)
    ..close();

  static Path _star(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();
}

/// The heart alone, for use inside the app.
class LogoHeart extends StatelessWidget {
  const LogoHeart({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _HeartPainter());
}

class _HeartPainter extends CustomPainter {
  const _HeartPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 340);
    canvas.translate(-86, -94);
    Logo.heart(canvas);
  }

  @override
  bool shouldRepaint(_HeartPainter old) => false;
}
