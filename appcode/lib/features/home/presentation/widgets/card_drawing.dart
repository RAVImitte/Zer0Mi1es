import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

Paint get cardInk => Paint()
  ..color = AppColors.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = 3
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void drawShape(Canvas canvas, Path path, Color fill) => canvas
  ..drawPath(path, Paint()..color = fill)
  ..drawPath(path, cardInk);

/// The outline of something that is not there yet.
void drawDashed(Canvas canvas, Path path) {
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 8.5) {
      canvas.drawPath(
        metric.extractPath(at, at + 4),
        cardInk..strokeWidth = 2.5,
      );
    }
  }
}

/// Small drawings share one 84 by 66 canvas, scaled to the card.
abstract class CardDrawing extends CustomPainter {
  const CardDrawing();

  void draw(Canvas canvas);

  @override
  void paint(Canvas canvas, Size size) {
    final fit = applyBoxFit(BoxFit.contain, const Size(84, 66), size);
    final scale = fit.destination.width / 84;
    canvas
      ..save()
      ..translate((size.width - 84 * scale) / 2, (size.height - 66 * scale) / 2)
      ..scale(scale);
    draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CardDrawing old) => false;
}
