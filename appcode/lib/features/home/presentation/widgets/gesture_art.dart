import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/domain/figure_pose.dart';
import '../../../figure/presentation/figure_painter.dart';

/// The drawing printed on a kiss, hug, sorry or promise card.
class GestureArt extends StatelessWidget {
  const GestureArt({
    super.key,
    required this.type,
    required this.me,
    required this.myClothes,
    required this.partner,
    required this.partnerClothes,
  });

  static const types = {'Kiss', 'Hug', 'Sorry', 'Promise'};

  final String type;
  final Figure me;
  final Clothes myClothes;
  final Figure partner;
  final Clothes partnerClothes;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: GesturePainter(type, me, myClothes, partner, partnerClothes),
        child: const SizedBox.expand(),
      );
}

class GesturePainter extends CustomPainter {
  GesturePainter(
      this.type, this.me, this.myClothes, this.partner, this.partnerClothes);

  final String type;
  final Figure me;
  final Clothes myClothes;
  final Figure partner;
  final Clothes partnerClothes;

  Paint _line([double width = 4]) => Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas c, Path p, Color fill) {
    c.drawPath(p, Paint()..color = fill);
    c.drawPath(p, _line());
  }

  @override
  void paint(Canvas canvas, Size size) {
    const art = 150.0;
    final scale = size.shortestSide / art;
    canvas.translate((size.width - art * scale) / 2,
        (size.height - art * scale) / 2);
    canvas.scale(scale);
    switch (type) {
      case 'Kiss':
        _kiss(canvas);
      case 'Hug':
        _hug(canvas);
      case 'Sorry':
        _sorry(canvas);
      case 'Promise':
        _promise(canvas);
    }
  }

  void _kiss(Canvas canvas) {
    canvas.translate(75, 75);
    canvas.rotate(-0.16);
    canvas.translate(-75, -75);
    final upper = Path()
      ..moveTo(12, 76)
      ..cubicTo(30, 58, 44, 38, 58, 40)
      ..cubicTo(68, 41, 72, 50, 75, 50)
      ..cubicTo(78, 50, 82, 41, 92, 40)
      ..cubicTo(106, 38, 120, 58, 138, 76)
      ..cubicTo(112, 72, 92, 78, 75, 78)
      ..cubicTo(58, 78, 38, 72, 12, 76)
      ..close();
    final lower = Path()
      ..moveTo(12, 76)
      ..cubicTo(38, 82, 58, 84, 75, 84)
      ..cubicTo(92, 84, 112, 82, 138, 76)
      ..cubicTo(122, 106, 100, 118, 75, 118)
      ..cubicTo(50, 118, 28, 106, 12, 76)
      ..close();
    _shape(canvas, upper, AppColors.red);
    _shape(canvas, lower, AppColors.red);
    canvas.drawPath(
      Path()
        ..moveTo(56, 101)
        ..quadraticBezierTo(75, 108, 94, 101),
      _line(4)..color = Colors.white,
    );
  }

  /// The two of them as they are drawn everywhere else, from the waist up.
  void _hug(Canvas canvas) {
    FigureArt art(Figure figure, Clothes clothes) => FigureArt(
          figure: figure.copyWith(held: HeldThing.nothing),
          clothes: clothes,
          mood: FaceMood.happy,
          pose: const FigurePose(wrap: 1, tilt: 0.1, blush: 1),
        );
    final mine = art(me, myClothes), theirs = art(partner, partnerClothes);
    const scale = 0.68, apart = 43.0;
    void half(bool right, void Function() draw) {
      canvas.save();
      canvas.translate(75, 150);
      canvas.scale(right ? scale : -scale, scale);
      canvas.translate(apart - FigureArt.feet.dx, -222);
      draw();
      canvas.restore();
    }

    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(-20, -20, 190, 170));
    half(true,
        () => theirs.paint(canvas, innerArm: false, shadow: false, feelings: false));
    half(false,
        () => mine.paint(canvas, innerArm: false, shadow: false, feelings: false));
    half(true, () => theirs.paintInnerArm(canvas));
    half(false, () => mine.paintInnerArm(canvas));
    canvas.restore();
  }

  /// A flower that has dropped its head, still being offered.
  void _sorry(Canvas canvas) {
    final stem = Path()
      ..moveTo(62, 146)
      ..cubicTo(58, 100, 50, 52, 78, 40)
      ..cubicTo(98, 32, 108, 46, 108, 62);
    canvas.drawPath(stem, _line(13));
    canvas.drawPath(stem, _line(6)..color = AppColors.leaf);
    _shape(
      canvas,
      Path()
        ..moveTo(60, 116)
        ..quadraticBezierTo(24, 112, 20, 84)
        ..quadraticBezierTo(50, 84, 60, 116)
        ..close(),
      AppColors.leaf,
    );
    for (final c in const [
      Offset(93, 78), Offset(123, 78), Offset(98, 98), Offset(118, 98), //
    ]) {
      _shape(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: 14)),
          AppColors.red);
    }
    _shape(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(108, 82), radius: 11)),
      AppColors.sun,
    );
    _shape(
      canvas,
      Path()
        ..moveTo(112, 118)
        ..quadraticBezierTo(124, 134, 112, 138)
        ..quadraticBezierTo(100, 134, 112, 118)
        ..close(),
      AppColors.red,
    );
  }

  /// Two loops that hold each other.
  void _promise(Canvas canvas) {
    void ring(Offset c, Color color, {double from = 0, double sweep = 6.2832}) {
      final box = Rect.fromCircle(center: c, radius: 34);
      canvas.drawArc(box, from, sweep, false,
          _line(21)..strokeCap = StrokeCap.butt);
      canvas.drawArc(box, from, sweep, false,
          _line(13)
            ..strokeCap = StrokeCap.butt
            ..color = color);
    }

    const a = Offset(53, 75);
    const b = Offset(97, 75);
    ring(a, myClothes.top);
    ring(b, partnerClothes.top);
    // Redraw the piece of the first loop that passes over the second.
    ring(a, myClothes.top, from: 0.35, sweep: 1.0);
  }

  @override
  bool shouldRepaint(GesturePainter old) =>
      old.type != type ||
      old.me != me ||
      old.partner != partner ||
      old.myClothes != myClothes ||
      old.partnerClothes != partnerClothes;
}
