import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../figure/presentation/figure_painter.dart';

/// The box that keeps notes and voice messages. [open] lifts the lid.
class BoxArt extends StatelessWidget {
  const BoxArt({super.key, this.open = 0, this.size = 96});

  final double open;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, size * 0.8),
    painter: _BoxPainter(open),
  );
}

class _BoxPainter extends CustomPainter {
  const _BoxPainter(this.open);

  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final line = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round;
    void shape(RRect r, Color fill) => canvas
      ..drawRRect(r, Paint()..color = fill)
      ..drawRRect(r, line);
    if (open > 0.02) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(12, 24, 76, 16),
          const Radius.circular(5),
        ),
        Paint()..color = AppColors.ink,
      );
    }
    shape(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(10, 34, 80, 42),
        bottomLeft: const Radius.circular(13),
        bottomRight: const Radius.circular(13),
      ),
      AppColors.blush,
    );
    final heart = heartPath(const Offset(50, 55), 11);
    canvas
      ..drawPath(heart, Paint()..color = Colors.white)
      ..drawPath(heart, line..strokeWidth = 3);
    line.strokeWidth = 4;
    // The lid swings up from its left corner.
    canvas
      ..save()
      ..translate(6, 34)
      ..rotate(-open * math.pi * 0.3)
      ..translate(-6, -34);
    shape(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5, 18, 90, 17),
        const Radius.circular(8),
      ),
      AppColors.red,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.open != open;
}
