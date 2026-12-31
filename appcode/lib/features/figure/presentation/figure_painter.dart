import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/figure.dart';
import '../domain/figure_pose.dart';

Path heartPath(Offset c, double r) => Path()
  ..moveTo(c.dx, c.dy + r * 0.95)
  ..cubicTo(c.dx - r * 1.7, c.dy - r * 0.15, c.dx - r * 0.75, c.dy - r * 1.35,
      c.dx, c.dy - r * 0.35)
  ..cubicTo(c.dx + r * 0.75, c.dy - r * 1.35, c.dx + r * 1.7, c.dy - r * 0.15,
      c.dx, c.dy + r * 0.95)
  ..close();

Path starPath(Offset c, double r) {
  final path = Path();
  for (var i = 0; i < 8; i++) {
    final reach = i.isEven ? r : r * 0.36;
    final at = c + Offset.fromDirection(i * math.pi / 4 - math.pi / 2, reach);
    i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
  }
  return path..close();
}

/// One small person, head to toe: big head, short body, real clothes.
///
/// Drawn facing us inside [box]. Their inner side, towards the partner, is on
/// the left; mirror the canvas for the other half of the couple.
class FigureArt {
  const FigureArt({
    required this.figure,
    required this.clothes,
    this.mood = FaceMood.calm,
    this.pose = const FigurePose(),
    this.time = 0,
  });

  static const box = Rect.fromLTWH(56, 14, 196, 284);
  static const headBox = Rect.fromLTWH(76, 12, 128, 134);
  static const topBox = Rect.fromLTWH(74, 128, 132, 100);
  static const legsBox = Rect.fromLTWH(74, 196, 132, 104);
  static const thingBox = Rect.fromLTWH(170, 104, 80, 104);
  static const feet = Offset(140, 294);

  final Figure figure;
  final Clothes clothes;
  final FaceMood mood;
  final FigurePose pose;

  /// Seconds, for blinking, tears and floating things. 0 holds still.
  final double time;

  FaceMood get _face => pose.face ?? mood;

  static const _line = 3.0;

  Paint get _ink => Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = _line
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas canvas, Path path, Color fill) {
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(path, _ink);
  }

  /// Stitches and folds stay visible on black as well as white.
  Color _detail(Color cloth) => cloth.computeLuminance() < 0.12
      ? Color.lerp(cloth, Colors.white, 0.45)!
      : Color.lerp(cloth, AppColors.ink, 0.45)!;

  Color _lighter(Color cloth, [double by = 0.35]) =>
      Color.lerp(cloth, Colors.white, by)!;

  void _enter(Canvas canvas) {
    canvas.save();
    canvas.translate(feet.dx + pose.shake, feet.dy - pose.hop);
    canvas.rotate(-pose.lean);
    canvas.scale(1 + pose.squash * 0.6, 1 - pose.squash);
    canvas.translate(-feet.dx, -feet.dy);
  }

  void paint(Canvas canvas, {bool innerArm = true, bool shadow = true, bool feelings = true}) {
    if (shadow) {
      final small = 1 - pose.hop / 60;
      canvas.drawOval(
        Rect.fromCenter(
            center: feet.translate(0, 1), width: 104 * small, height: 15),
        Paint()..color = const Color(0x2E3B1B3F),
      );
    }
    _enter(canvas);
    if (_hairFallsBehind) _behindHair(canvas);
    if (clothes.topKind == TopKind.hoodie) _hood(canvas);
    _outerArm(canvas);
    if (innerArm) _innerArm(canvas);
    _legs(canvas);
    _torso(canvas);
    _neckwear(canvas);
    _head(canvas);
    _hand(canvas);
    if (feelings) _feelings(canvas);
    canvas.restore();
  }

  /// Drawn after both people in a hug, so arms go around instead of behind.
  void paintInnerArm(Canvas canvas) {
    _enter(canvas);
    _innerArm(canvas);
    canvas.restore();
  }

  // Arms -----------------------------------------------------------------

  /// Share of the arm the sleeve covers.
  double get _sleeve => switch (clothes.topKind) {
        TopKind.tee ||
        TopKind.dress ||
        TopKind.polo ||
        TopKind.jersey ||
        TopKind.cropTop => 0.42,
        TopKind.tank => 0,
        _ => 0.9,
      };

  Offset get _outerHand =>
      Offset.lerp(const Offset(207, 206), const Offset(212, 176), pose.armsUp)!;

  void _arm(Canvas canvas, Offset shoulder, Offset bend, Offset hand) {
    final path = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(bend.dx, bend.dy, hand.dx, hand.dy);
    Paint stroke(Color color, double width, StrokeCap cap) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = cap;
    canvas.drawPath(path, stroke(AppColors.ink, 22, StrokeCap.round));
    canvas.drawPath(path, stroke(figure.skinTone, 16, StrokeCap.round));
    if (_sleeve == 0) return;
    final metric = path.computeMetrics().first;
    final end = metric.length * _sleeve;
    canvas.drawPath(metric.extractPath(0, end + 1.5),
        stroke(AppColors.ink, 27, StrokeCap.butt));
    canvas.drawCircle(shoulder, 13.5, Paint()..color = AppColors.ink);
    canvas.drawPath(metric.extractPath(0, end - 1.5),
        stroke(clothes.top, 21, StrokeCap.butt));
    canvas.drawCircle(shoulder, 10.5, Paint()..color = clothes.top);
    if (_sleeve > 0.5) {
      canvas.drawPath(metric.extractPath(end - 8, end - 6),
          stroke(_detail(clothes.top), 21, StrokeCap.butt));
    }
  }

  void _outerArm(Canvas canvas) => _arm(
        canvas,
        const Offset(164, 160),
        Offset.lerp(const Offset(202, 172), const Offset(206, 176),
            pose.armsUp)!,
        _outerHand,
      );

  void _innerArm(Canvas canvas) {
    var bend = Offset.lerp(
        const Offset(78, 172), const Offset(64, 160), pose.armsUp)!;
    var hand = Offset.lerp(
        const Offset(74, 206), const Offset(66, 104), pose.armsUp)!;
    void towards(double by, Offset toBend, Offset toHand) {
      bend = Offset.lerp(bend, toBend, by)!;
      hand = Offset.lerp(hand, toHand, by)!;
    }

    towards(math.max(pose.reach, pose.offer), const Offset(84, 192),
        const Offset(48, 184));
    towards(pose.wrap, const Offset(86, 204), const Offset(44, 188));
    const shoulder = Offset(116, 160);
    _arm(canvas, shoulder, bend, hand);
    _wrist(canvas, shoulder, bend, hand);
    if (pose.offer > 0.2) {
      canvas.save();
      canvas.translate(hand.dx, hand.dy);
      canvas.scale(pose.offer);
      canvas.translate(-210, -200);
      _drawThing(canvas, HeldThing.flower);
      canvas.restore();
      canvas.drawCircle(hand, 9.5, Paint()..color = figure.skinTone);
      canvas.drawCircle(hand, 9.5, _ink);
    }
  }

  /// A watch or bracelet, on the arm that never holds anything. It follows the
  /// arm, so it stays put through waves, hugs and holding hands.
  void _wrist(Canvas canvas, Offset shoulder, Offset bend, Offset hand) {
    final watch = figure.extras.contains(Extra.watch);
    if (!watch && !figure.extras.contains(Extra.bracelet)) return;
    final arm = (Path()
          ..moveTo(shoulder.dx, shoulder.dy)
          ..quadraticBezierTo(bend.dx, bend.dy, hand.dx, hand.dy))
        .computeMetrics()
        .first;
    final at = arm.getTangentForOffset(arm.length - 12)!;
    canvas.save();
    canvas.translate(at.position.dx, at.position.dy);
    canvas.rotate(math.atan2(at.vector.dy, at.vector.dx) - math.pi / 2);
    if (watch) {
      _shape(canvas, _round(-12, -4.5, 24, 9, 3), AppColors.ink);
      _shape(canvas, Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 8)),
          Colors.white);
      canvas.drawLine(Offset.zero, const Offset(0, -4.5), _ink..strokeWidth = 2);
      canvas.drawLine(Offset.zero, const Offset(3, 1), _ink..strokeWidth = 2);
    } else {
      _shape(canvas, _round(-12, -3.5, 24, 7, 3.5), AppColors.sun);
      _shape(canvas, heartPath(const Offset(0, 2), 5), AppColors.red);
    }
    canvas.restore();
  }

  // Clothes --------------------------------------------------------------

  void _legs(Canvas canvas) {
    final kind = clothes.onePiece ? BottomKind.skirt : clothes.bottomKind;
    final cloth = clothes.bottom;
    final bare = kind == BottomKind.shorts || kind == BottomKind.skirt;
    if (bare) {
      for (final x in const [118.0, 162.0]) {
        _shape(
          canvas,
          Path()..addRect(Rect.fromCenter(
              center: Offset(x, 252), width: 24, height: 60)),
          figure.skinTone,
        );
      }
    }
    for (final x in const [99.0, 143.0]) {
      final shoe = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, 271, 38, 22),
        topLeft: const Radius.circular(14),
        topRight: const Radius.circular(14),
        bottomLeft: const Radius.circular(7),
        bottomRight: const Radius.circular(7),
      );
      _shape(canvas, Path()..addRRect(shoe), Colors.white);
      canvas.drawLine(Offset(x + 2, 286), Offset(x + 36, 286),
          _ink..color = AppColors.blush);
    }
    if (clothes.onePiece) return;
    final detail = _ink
      ..color = _detail(cloth)
      ..strokeWidth = 2.4;
    Path trousers(double hem, double ankle) => Path()
      ..moveTo(100, 204)
      ..lineTo(180, 204)
      ..lineTo(178 - ankle, hem)
      ..lineTo(147, hem)
      ..lineTo(142, 240)
      ..lineTo(138, 240)
      ..lineTo(133, hem)
      ..lineTo(102 + ankle, hem)
      ..close();
    switch (kind) {
      case BottomKind.jeans:
        _shape(canvas, trousers(276, 0), cloth);
        // Turned-up cuffs and pocket stitching say denim.
        for (final x in const [100.0, 145.0]) {
          _shape(
            canvas,
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                  Rect.fromLTWH(x, 266, 35, 12), const Radius.circular(4))),
            _lighter(cloth, 0.45),
          );
        }
        for (final (a, b) in const [(104.0, 122.0), (176.0, 158.0)]) {
          canvas.drawPath(
            Path()
              ..moveTo(b, 216)
              ..quadraticBezierTo(b, 230, a, 232),
            detail,
          );
        }
      case BottomKind.trousers:
        _shape(canvas, trousers(277, 0), cloth);
        canvas.drawLine(const Offset(118, 224), const Offset(118, 272), detail);
        canvas.drawLine(const Offset(162, 224), const Offset(162, 272), detail);
      case BottomKind.joggers:
        _shape(canvas, trousers(270, 5), cloth);
        final stripe = Paint()
          ..color = _lighter(cloth, 0.75)
          ..strokeWidth = 6;
        canvas.drawLine(const Offset(105.5, 218), const Offset(110, 262), stripe);
        canvas.drawLine(const Offset(174.5, 218), const Offset(170, 262), stripe);
        for (final x in const [107.0, 146.0]) {
          _shape(
            canvas,
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                  Rect.fromLTWH(x, 264, 27, 10), const Radius.circular(4))),
            _detail(cloth),
          );
        }
      case BottomKind.shorts:
        _shape(canvas, trousers(250, -3), cloth);
        canvas.drawLine(const Offset(104, 243), const Offset(132, 243), detail);
        canvas.drawLine(const Offset(148, 243), const Offset(176, 243), detail);
      case BottomKind.skirt:
        _shape(
          canvas,
          Path()
            ..moveTo(102, 204)
            ..lineTo(178, 204)
            ..lineTo(194, 248)
            ..quadraticBezierTo(140, 262, 86, 248)
            ..close(),
          cloth,
        );
        for (final (a, b) in const [
          (118.0, 110.0), (140.0, 140.0), (162.0, 170.0), //
        ]) {
          canvas.drawLine(Offset(a, 222), Offset(b, 250), detail);
        }
      case BottomKind.longSkirt:
        _shape(
          canvas,
          Path()
            ..moveTo(102, 204)
            ..lineTo(178, 204)
            ..lineTo(192, 274)
            ..quadraticBezierTo(140, 286, 88, 274)
            ..close(),
          cloth,
        );
        for (final (a, b) in const [
          (120.0, 110.0), (140.0, 140.0), (160.0, 170.0), //
        ]) {
          canvas.drawLine(Offset(a, 226), Offset(b, 274), detail);
        }
      case BottomKind.leggings:
        _shape(
          canvas,
          Path()
            ..moveTo(102, 204)
            ..lineTo(178, 204)
            ..quadraticBezierTo(178, 244, 171, 272)
            ..lineTo(150, 272)
            ..lineTo(141, 236)
            ..lineTo(139, 236)
            ..lineTo(130, 272)
            ..lineTo(109, 272)
            ..quadraticBezierTo(102, 244, 102, 204)
            ..close(),
          cloth,
        );
        canvas.drawLine(const Offset(110, 265), const Offset(130, 265), detail);
        canvas.drawLine(const Offset(150, 265), const Offset(170, 265), detail);
      case BottomKind.cargos:
        _shape(canvas, trousers(277, -3), cloth);
        for (final x in const [99.0, 159.0]) {
          _shape(canvas, _round(x, 234, 22, 22, 4), _lighter(cloth, 0.16));
          canvas.drawLine(Offset(x + 2, 241), Offset(x + 20, 241), detail);
        }
    }
  }

  void _hood(Canvas canvas) => _shape(
        canvas,
        Path()
          ..moveTo(98, 160)
          ..quadraticBezierTo(94, 124, 140, 122)
          ..quadraticBezierTo(186, 124, 182, 160)
          ..close(),
        _detail(clothes.top),
      );

  Path _bodice(double hem, {double flare = 0, double shoulder = 0}) => Path()
    ..moveTo(116 + shoulder, 143)
    ..quadraticBezierTo(101 + shoulder, 145, 101, 164)
    ..lineTo(98 - flare, hem)
    ..quadraticBezierTo(140, hem + 9, 182 + flare, hem)
    ..lineTo(179, 164)
    ..quadraticBezierTo(179 - shoulder, 145, 164 - shoulder, 143)
    ..close();

  void _neck(Canvas canvas, {double depth = 14, bool pointed = false}) {
    final path = Path()..moveTo(123, 134);
    if (pointed) {
      path
        ..lineTo(125, 146)
        ..lineTo(140, 146 + depth)
        ..lineTo(155, 146);
    } else {
      path
        ..lineTo(123, 145)
        ..quadraticBezierTo(140, 145 + depth, 157, 145);
    }
    path
      ..lineTo(157, 134)
      ..close();
    _shape(canvas, path, figure.skinTone);
  }

  void _buttons(Canvas canvas, List<double> at, Color color) {
    for (final y in at) {
      canvas.drawCircle(Offset(140, y), 2.6, Paint()..color = color);
    }
  }

  void _torso(Canvas canvas) {
    final cloth = clothes.top;
    final line = _ink
      ..color = _detail(cloth)
      ..strokeWidth = 2.6;
    switch (clothes.topKind) {
      case TopKind.tee:
        _shape(canvas, _bodice(214), cloth);
        _neck(canvas);
        canvas.drawPath(
          Path()
            ..moveTo(119, 148)
            ..quadraticBezierTo(140, 167, 161, 148),
          line,
        );
      case TopKind.tank:
        _shape(canvas, _bodice(214, shoulder: 9), cloth);
        _neck(canvas, depth: 26);
      case TopKind.shirt:
        _shape(canvas, _bodice(216), cloth);
        _neck(canvas, depth: 13, pointed: true);
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 140 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(15), 139)
              ..lineTo(x(0), 160)
              ..lineTo(x(15), 169)
              ..lineTo(x(26), 146)
              ..close(),
            _lighter(cloth, 0.5),
          );
        }
        canvas.drawLine(const Offset(140, 164), const Offset(140, 219), line);
        _buttons(canvas, const [176, 190, 204], _detail(cloth));
        canvas.drawRect(const Rect.fromLTWH(154, 178, 15, 14), line);
      case TopKind.hoodie:
        _shape(canvas, _bodice(218), cloth);
        _neck(canvas, depth: 9);
        _shape(
          canvas,
          Path()
            ..moveTo(119, 218)
            ..lineTo(119, 204)
            ..lineTo(127, 192)
            ..lineTo(153, 192)
            ..lineTo(161, 204)
            ..lineTo(161, 218)
            ..close(),
          _lighter(cloth, 0.14),
        );
        final cord = _ink
          ..color = Colors.white
          ..strokeWidth = 3.4;
        canvas.drawLine(const Offset(131, 153), const Offset(130, 176), cord);
        canvas.drawLine(const Offset(149, 153), const Offset(150, 176), cord);
        canvas.drawPath(
          Path()
            ..moveTo(101, 211)
            ..quadraticBezierTo(140, 220, 179, 211),
          line,
        );
      case TopKind.sweater:
        final body = _bodice(216);
        canvas.drawPath(body, Paint()..color = cloth);
        canvas.save();
        canvas.clipPath(body);
        final stripe = _lighter(cloth, 0.62);
        for (final y in const [172.0, 190.0]) {
          canvas.drawRect(Rect.fromLTWH(90, y, 100, 9), Paint()..color = stripe);
        }
        for (var x = 100.0; x < 182; x += 8) {
          canvas.drawLine(Offset(x, 210), Offset(x, 224), line);
        }
        canvas.restore();
        canvas.drawPath(body, _ink);
        _neck(canvas, depth: 6);
        canvas.drawPath(
          Path()
            ..moveTo(120, 143)
            ..quadraticBezierTo(140, 157, 160, 143),
          _ink..strokeWidth = 11,
        );
        canvas.drawPath(
          Path()
            ..moveTo(120, 143)
            ..quadraticBezierTo(140, 157, 160, 143),
          _ink
            ..strokeWidth = 5.5
            ..color = cloth,
        );
      case TopKind.jacket:
        _shape(canvas, _bodice(214), Colors.white);
        _neck(canvas);
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 140 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(21), 142)
              ..quadraticBezierTo(x(40), 145, x(40), 164)
              ..lineTo(x(43), 218)
              ..quadraticBezierTo(x(28), 222, x(13), 222)
              ..lineTo(x(10), 172)
              ..close(),
            cloth,
          );
          _shape(
            canvas,
            Path()
              ..moveTo(x(18), 140)
              ..lineTo(x(7), 174)
              ..lineTo(x(25), 168)
              ..lineTo(x(31), 146)
              ..close(),
            _lighter(cloth, 0.22),
          );
          canvas.drawLine(Offset(x(22), 200), Offset(x(33), 197), line);
        }
      case TopKind.kurta:
        _shape(canvas, _bodice(248, flare: 5), cloth);
        _neck(canvas, depth: 8);
        final trim = _lighter(cloth, 0.6);
        _shape(
          canvas,
          Path()
            ..addRRect(RRect.fromRectAndRadius(
                const Rect.fromLTWH(134, 151, 12, 40),
                const Radius.circular(4))),
          trim,
        );
        _buttons(canvas, const [160, 171, 182], AppColors.ink);
        canvas.drawLine(const Offset(99, 224), const Offset(97, 248), line);
        canvas.drawLine(const Offset(181, 224), const Offset(183, 248), line);
        canvas.drawPath(
          Path()
            ..moveTo(98, 240)
            ..quadraticBezierTo(140, 249, 182, 240),
          _ink
            ..color = trim
            ..strokeWidth = 4,
        );
      case TopKind.dress:
        _shape(
          canvas,
          Path()
            ..moveTo(116, 143)
            ..quadraticBezierTo(101, 145, 103, 164)
            ..lineTo(108, 190)
            ..lineTo(82, 250)
            ..quadraticBezierTo(140, 268, 198, 250)
            ..lineTo(172, 190)
            ..lineTo(177, 164)
            ..quadraticBezierTo(179, 145, 164, 143)
            ..close(),
          cloth,
        );
        _neck(canvas, depth: 18);
        for (final (a, b) in const [
          (122.0, 108.0), (140.0, 140.0), (158.0, 172.0), //
        ]) {
          canvas.drawLine(Offset(a, 206), Offset(b, 250), line);
        }
        _shape(
          canvas,
          Path()
            ..addRRect(RRect.fromRectAndRadius(
                const Rect.fromLTWH(105, 185, 70, 11),
                const Radius.circular(5))),
          _lighter(cloth, 0.55),
        );
      case TopKind.polo:
        _shape(canvas, _bodice(215), cloth);
        _neck(canvas, depth: 12, pointed: true);
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 140 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(15), 139)
              ..lineTo(x(1), 158)
              ..lineTo(x(14), 163)
              ..lineTo(x(24), 146)
              ..close(),
            _lighter(cloth, 0.6),
          );
        }
        canvas.drawLine(const Offset(140, 160), const Offset(140, 184), line);
        _buttons(canvas, const [168, 178], _detail(cloth));
        canvas.drawPath(heartPath(const Offset(161, 178), 4.5),
            Paint()..color = _lighter(cloth, 0.7));
      case TopKind.jersey:
        final kit = _bodice(216);
        _shape(canvas, kit, cloth);
        canvas.save();
        canvas.clipPath(kit);
        for (final x in const [100.0, 172.0]) {
          canvas.drawRect(Rect.fromLTWH(x, 164, 8, 60),
              Paint()..color = _lighter(cloth, 0.75));
        }
        canvas.restore();
        canvas.drawPath(kit, _ink);
        _neck(canvas, depth: 15, pointed: true);
        // A big number 7.
        final seven = Path()
          ..moveTo(130, 176)
          ..lineTo(150, 176)
          ..lineTo(137, 204);
        canvas.drawPath(seven, _ink..strokeWidth = 9);
        canvas.drawPath(
            seven,
            _ink
              ..strokeWidth = 5
              ..color = Colors.white);
      case TopKind.blazer:
        _shape(canvas, _bodice(214), Colors.white);
        _neck(canvas, depth: 10, pointed: true);
        _shape(
          canvas,
          Path()
            ..moveTo(135, 156)
            ..lineTo(145, 156)
            ..lineTo(143, 164)
            ..lineTo(147, 192)
            ..lineTo(140, 201)
            ..lineTo(133, 192)
            ..lineTo(137, 164)
            ..close(),
          AppColors.red,
        );
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 140 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(20), 142)
              ..quadraticBezierTo(x(40), 145, x(40), 164)
              ..lineTo(x(44), 222)
              ..quadraticBezierTo(x(20), 228, x(6), 222)
              ..lineTo(x(1), 198)
              ..close(),
            cloth,
          );
          _shape(
            canvas,
            Path()
              ..moveTo(x(18), 140)
              ..lineTo(x(1), 198)
              ..lineTo(x(24), 174)
              ..lineTo(x(20), 166)
              ..lineTo(x(29), 162)
              ..lineTo(x(27), 144)
              ..close(),
            _lighter(cloth, 0.2),
          );
          canvas.drawLine(Offset(x(18), 206), Offset(x(33), 204), line);
        }
        canvas.drawCircle(
            const Offset(140, 207), 3, Paint()..color = _detail(cloth));
      case TopKind.blouse:
        _shape(canvas, _bodice(212, flare: 5), cloth);
        _neck(canvas, depth: 20);
        // A soft bow at the neck and gathers below it.
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 140 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(0), 164)
              ..quadraticBezierTo(x(12), 150, x(22), 158)
              ..quadraticBezierTo(x(24), 170, x(0), 164)
              ..close(),
            _lighter(cloth, 0.55),
          );
          canvas.drawLine(Offset(x(2), 168), Offset(x(8), 184), _ink);
          canvas.drawLine(Offset(x(22), 192), Offset(x(26), 214), line);
        }
        canvas.drawCircle(const Offset(140, 165), 4, Paint()..color = AppColors.ink);
      case TopKind.cropTop:
        _shape(canvas, _bodice(207), figure.skinTone);
        canvas.drawLine(const Offset(140, 199), const Offset(140, 203),
            _ink..strokeWidth = 2.4);
        _shape(canvas, _bodice(187), cloth);
        _neck(canvas, depth: 18);
        canvas.drawPath(
          Path()
            ..moveTo(101, 182)
            ..quadraticBezierTo(140, 191, 179, 182),
          line,
        );
    }
  }

  void _neckwear(Canvas canvas) {
    if (figure.extras.contains(Extra.bag)) {
      final strap = Path()
        ..moveTo(119, 146)
        ..lineTo(166, 200);
      canvas.drawPath(strap, _ink..strokeWidth = 8);
      canvas.drawPath(
          strap,
          _ink
            ..strokeWidth = 3
            ..color = AppColors.blush);
      _shape(canvas, _round(148, 194, 36, 27, 8), AppColors.blush);
      canvas.drawLine(const Offset(149, 205), const Offset(183, 205), _ink);
      canvas.drawCircle(const Offset(166, 206), 3.4, Paint()..color = AppColors.sun);
      canvas.drawCircle(const Offset(166, 206), 3.4, _ink..strokeWidth = 2);
    }
    if (figure.extras.contains(Extra.chain)) {
      final links = Path()
        ..moveTo(120, 145)
        ..quadraticBezierTo(140, 182, 160, 145);
      canvas.drawPath(links, _ink..strokeWidth = 7);
      canvas.drawPath(
          links,
          _ink
            ..strokeWidth = 3.4
            ..color = AppColors.sun);
    }
    if (figure.extras.contains(Extra.necklace)) {
      canvas.drawPath(
        Path()
          ..moveTo(121, 145)
          ..quadraticBezierTo(140, 178, 159, 145),
        _ink
          ..color = AppColors.sun
          ..strokeWidth = 3.4,
      );
      _shape(canvas, heartPath(const Offset(140, 165), 6), AppColors.red);
    }
    if (figure.extras.contains(Extra.scarf)) {
      _shape(
        canvas,
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              const Rect.fromLTWH(115, 148, 17, 42), const Radius.circular(6))),
        AppColors.red,
      );
      _shape(
        canvas,
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              const Rect.fromLTWH(107, 135, 66, 20), const Radius.circular(10))),
        AppColors.red,
      );
      final stripe = _ink..color = Colors.white;
      canvas.drawLine(const Offset(117, 180), const Offset(130, 180), stripe);
      canvas.drawLine(const Offset(152, 139), const Offset(152, 151), stripe);
    }
  }

  // Head -----------------------------------------------------------------

  bool get _hairFallsBehind =>
      figure.hair == HairStyle.long || figure.hair == HairStyle.locs;

  /// What shows where hair would be.
  Color get _headTone => switch (figure.hair) {
        HairStyle.covered => figure.scarfTone,
        HairStyle.bald => figure.skinTone,
        _ => figure.hairTone,
      };

  /// One rope of hair, with its twists and sometimes a gold cuff.
  void _loc(Canvas canvas, Offset from, Offset bend, Offset to,
      {double width = 12, double? cuff, bool twisted = true}) {
    final rope = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy);
    canvas.drawPath(rope, _ink..strokeWidth = width + _line * 2);
    canvas.drawPath(
        rope,
        _ink
          ..strokeWidth = width
          ..color = figure.hairTone);
    final metric = rope.computeMetrics().first;
    final twist = _ink
      ..strokeWidth = 1.8
      ..color = _detail(figure.hairTone).withValues(alpha: 0.55);
    for (var d = 16.0; twisted && d < metric.length - 8; d += 17) {
      final at = metric.getTangentForOffset(d)!;
      final along = at.vector / at.vector.distance;
      final across = Offset(-along.dy, along.dx) * (width * 0.3);
      canvas.drawLine(at.position - across - along * 2,
          at.position + across + along * 2, twist);
    }
    if (cuff == null) return;
    final ring = metric.extractPath(
        metric.length * cuff - 3.5, metric.length * cuff + 3.5);
    canvas.drawPath(
        ring,
        _ink
          ..strokeCap = StrokeCap.butt
          ..strokeWidth = width + 6);
    final gold = metric.extractPath(
        metric.length * cuff - 2, metric.length * cuff + 2);
    canvas.drawPath(
        gold,
        _ink
          ..strokeCap = StrokeCap.butt
          ..strokeWidth = width + 3
          ..color = AppColors.sun);
  }

  void _pose(Canvas canvas) {
    canvas.translate(140, 140);
    canvas.rotate(-pose.tilt);
    canvas.translate(-140, -140);
    if (_face == FaceMood.devastated || _face == FaceMood.asleep) {
      canvas.translate(0, 3);
    }
  }

  void _behindHair(Canvas canvas) {
    canvas.save();
    _pose(canvas);
    final fall = Path()
      ..moveTo(92, 156)
      ..cubicTo(80, 60, 100, 34, 140, 34)
      ..cubicTo(180, 34, 200, 60, 188, 156)
      ..close();
    if (figure.hair == HairStyle.locs) {
      _shape(
        canvas,
        Path()
          ..moveTo(98, 140)
          ..cubicTo(84, 66, 100, 37, 140, 37)
          ..cubicTo(180, 37, 196, 66, 182, 140)
          ..close(),
        Color.lerp(figure.hairTone, AppColors.ink, 0.3)!,
      );
      for (final side in const [1.0, -1.0]) {
        Offset at(double x, double y) => Offset(140 + side * x, y);
        _loc(canvas, at(30, 62), at(43, 100), at(35, 163));
        _loc(canvas, at(36, 62), at(56, 100), at(48, 153), cuff: 0.86);
      }
    } else {
      _shape(canvas, fall, figure.hairTone);
    }
    canvas.restore();
  }

  Path get _faceShape => Path()
    ..moveTo(106, 86)
    ..quadraticBezierTo(106, 50, 140, 50)
    ..quadraticBezierTo(174, 50, 174, 86)
    ..lineTo(175, 102)
    ..quadraticBezierTo(174, 138, 140, 138)
    ..quadraticBezierTo(106, 138, 105, 102)
    ..close();

  void _head(Canvas canvas) {
    canvas.save();
    _pose(canvas);

    if (figure.hair == HairStyle.bun) {
      _shape(
        canvas,
        Path()..addOval(const Rect.fromLTWH(117, 17, 46, 38)),
        figure.hairTone,
      );
      final swirl = _ink
        ..strokeWidth = 2.2
        ..color = _detail(figure.hairTone);
      canvas
        ..drawArc(const Rect.fromLTWH(124, 23, 32, 27), 3.5, 2.4, false, swirl)
        ..drawArc(const Rect.fromLTWH(132, 29, 16, 14), 0.2, 3.6, false, swirl);
    }
    if (figure.hair == HairStyle.curly) {
      final cloud = Path();
      for (final c in const [
        Offset(104, 92), Offset(100, 74), Offset(108, 56), Offset(124, 44), //
        Offset(142, 40), Offset(160, 46), Offset(174, 58), Offset(181, 76),
        Offset(176, 93),
      ]) {
        cloud.addOval(Rect.fromCircle(center: c, radius: 15));
      }
      canvas.drawPath(cloud, _ink..strokeWidth = _line * 2);
      canvas.drawPath(cloud, Paint()..color = figure.hairTone);
    }

    if (figure.hair == HairStyle.pigtails) {
      for (final x in const [95.0, 185.0]) {
        _shape(
          canvas,
          Path()..addOval(Rect.fromCenter(center: Offset(x, 60), width: 36, height: 44)),
          figure.hairTone,
        );
      }
    }
    if (figure.hair == HairStyle.ponytail) {
      _shape(
        canvas,
        Path()
          ..moveTo(160, 48)
          ..cubicTo(204, 26, 212, 84, 197, 138)
          ..cubicTo(186, 126, 188, 92, 166, 78)
          ..close(),
        figure.hairTone,
      );
    }

    if (figure.hair == HairStyle.covered) {
      // The end of the scarf, resting on the chest.
      final cloth = figure.scarfTone;
      _shape(
        canvas,
        Path()
          ..moveTo(102, 126)
          ..cubicTo(92, 146, 93, 158, 101, 164)
          ..quadraticBezierTo(124, 182, 150, 174)
          ..quadraticBezierTo(178, 168, 182, 156)
          ..cubicTo(187, 146, 184, 136, 178, 126)
          ..close(),
        cloth,
      );
      final fold = _ink
        ..strokeWidth = 2.2
        ..color = _detail(cloth);
      canvas
        ..drawPath(
            Path()
              ..moveTo(107, 146)
              ..quadraticBezierTo(126, 164, 156, 158),
            fold)
        ..drawPath(
            Path()
              ..moveTo(124, 152)
              ..quadraticBezierTo(146, 158, 171, 148),
            fold);
    }

    // Ears sit behind the face.
    final ears = figure.hair != HairStyle.covered &&
        figure.hair != HairStyle.bun &&
        figure.hair != HairStyle.long &&
        figure.hair != HairStyle.bob;
    if (ears) {
      for (final x in const [104.0, 176.0]) {
        _shape(
          canvas,
          Path()
            ..addOval(Rect.fromCenter(
                center: Offset(x, 99), width: 13, height: 18)),
          figure.skinTone,
        );
      }
    }

    _shape(canvas, _faceShape, figure.skinTone);
    if (figure.beard) _beard(canvas);
    _cheeks(canvas);
    _features(canvas);
    if (figure.extras.contains(Extra.moustache)) _moustache(canvas);
    _frontHair(canvas);
    if (figure.extras.contains(Extra.earrings)) {
      for (final x in const [102.0, 178.0]) {
        _shape(canvas, heartPath(Offset(x, 114), 5.5), AppColors.sun);
      }
    }
    if (figure.extras.contains(Extra.sunglasses)) {
      _sunglasses(canvas);
    } else if (figure.glasses) {
      _glasses(canvas);
    }
    _headwear(canvas);
    canvas.restore();
  }

  void _beard(Canvas canvas) {
    final beard = Path()
      ..moveTo(105, 100)
      ..quadraticBezierTo(106, 140, 140, 140)
      ..quadraticBezierTo(174, 140, 175, 100)
      ..quadraticBezierTo(167, 112, 153, 108)
      ..quadraticBezierTo(140, 105, 127, 108)
      ..quadraticBezierTo(113, 112, 105, 100)
      ..close();
    _shape(canvas, beard, figure.hairTone);
    // A clear patch keeps the mouth readable at small sizes.
    canvas.drawOval(
      const Rect.fromLTWH(122, 106, 36, 20),
      Paint()..color = figure.skinTone,
    );
  }

  void _moustache(Canvas canvas) => _shape(
        canvas,
        Path()
          ..moveTo(140, 105)
          ..quadraticBezierTo(148, 101, 154, 106)
          ..quadraticBezierTo(158, 109, 162, 106)
          ..quadraticBezierTo(158, 115, 150, 113)
          ..quadraticBezierTo(143, 112, 140, 109)
          ..quadraticBezierTo(137, 112, 130, 113)
          ..quadraticBezierTo(122, 115, 118, 106)
          ..quadraticBezierTo(122, 109, 126, 106)
          ..quadraticBezierTo(132, 101, 140, 105)
          ..close(),
        figure.hairTone,
      );

  void _cheeks(Canvas canvas) {
    final glow = Paint()
      ..color = Color.lerp(const Color(0x73FF7FA5), const Color(0xE6FF5C8D),
          pose.blush.clamp(0, 1))!;
    final grow = 1 + 0.25 * pose.blush.clamp(0, 1);
    for (final x in const [117.0, 163.0]) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x, 110), width: 15 * grow, height: 9 * grow),
        glow,
      );
    }
  }

  void _frontHair(Canvas canvas) {
    final tone = figure.hairTone;
    switch (figure.hair) {
      case HairStyle.short:
        _shape(
          canvas,
          Path()
            ..moveTo(102, 88)
            ..cubicTo(92, 46, 116, 32, 142, 34)
            ..cubicTo(172, 34, 188, 54, 179, 88)
            ..quadraticBezierTo(172, 72, 162, 65)
            ..quadraticBezierTo(140, 78, 102, 88)
            ..close(),
          tone,
        );
      case HairStyle.locs:
        _shape(
          canvas,
          Path()
            ..moveTo(101, 88)
            ..quadraticBezierTo(99, 39, 140, 39)
            ..quadraticBezierTo(181, 39, 179, 88)
            ..quadraticBezierTo(166, 66, 140, 60)
            ..quadraticBezierTo(114, 66, 101, 88)
            ..close(),
          tone,
        );
        final rows = _ink
          ..strokeWidth = 2
          ..color = _detail(tone);
        for (final side in const [1.0, -1.0]) {
          Offset at(double x, double y) => Offset(140 + side * x, y);
          for (final (x, y) in const [(13.0, 60.0), (25.0, 65.0)]) {
            canvas.drawLine(at(x * 0.45, 43), at(x, y), rows);
          }
          _loc(canvas, at(34, 74), at(43, 100), at(37, 134),
              width: 11, cuff: side > 0 ? 0.8 : null);
        }
        // Two short ones fall over the forehead.
        _loc(canvas, const Offset(137, 52), const Offset(122, 58),
            const Offset(116, 76), width: 10, twisted: false);
        _loc(canvas, const Offset(143, 52), const Offset(157, 58),
            const Offset(162, 76), width: 10, twisted: false);
      case HairStyle.long:
        _shape(
          canvas,
          Path()
            ..moveTo(105, 90)
            ..quadraticBezierTo(104, 42, 140, 42)
            ..quadraticBezierTo(176, 42, 175, 90)
            ..quadraticBezierTo(154, 82, 141, 62)
            ..quadraticBezierTo(130, 82, 105, 90)
            ..close(),
          tone,
        );
      case HairStyle.bun:
        // A soft fringe, and a strand on each side of the face.
        _shape(
          canvas,
          Path()
            ..moveTo(101, 116)
            ..cubicTo(94, 62, 106, 40, 140, 40)
            ..cubicTo(174, 40, 186, 62, 179, 116)
            ..quadraticBezierTo(170, 110, 169, 94)
            ..quadraticBezierTo(168, 85, 164, 78)
            ..quadraticBezierTo(158, 85, 151, 80)
            ..quadraticBezierTo(145, 86, 138, 80)
            ..quadraticBezierTo(131, 86, 126, 80)
            ..quadraticBezierTo(120, 85, 116, 78)
            ..quadraticBezierTo(112, 85, 111, 94)
            ..quadraticBezierTo(110, 110, 101, 116)
            ..close(),
          tone,
        );
        final strands = _ink
          ..strokeWidth = 2
          ..color = _detail(tone);
        for (final (from, to) in const [
          (Offset(128, 62), Offset(126, 75)), (Offset(140, 60), Offset(139, 75)), //
          (Offset(152, 62), Offset(152, 75)),
        ]) {
          canvas.drawLine(from, to, strands);
        }
        _shape(canvas, _round(123, 38, 34, 10, 5), AppColors.blush);
      case HairStyle.bob:
        _shape(
          canvas,
          Path()
            ..moveTo(94, 122)
            ..cubicTo(86, 58, 104, 36, 140, 36)
            ..cubicTo(176, 36, 194, 58, 186, 122)
            ..quadraticBezierTo(176, 126, 168, 120)
            ..lineTo(168, 80)
            ..lineTo(112, 80)
            ..lineTo(112, 120)
            ..quadraticBezierTo(104, 126, 94, 122)
            ..close(),
          tone,
        );
      case HairStyle.curly:
        for (final c in const [
          Offset(118, 62), Offset(134, 57), Offset(150, 57), Offset(164, 64), //
        ]) {
          canvas.drawCircle(c, 11, Paint()..color = tone);
        }
      case HairStyle.buzz:
        _shape(
          canvas,
          Path()
            ..moveTo(107, 82)
            ..quadraticBezierTo(106, 47, 140, 47)
            ..quadraticBezierTo(174, 47, 173, 82)
            ..quadraticBezierTo(166, 66, 140, 66)
            ..quadraticBezierTo(114, 66, 107, 82)
            ..close(),
          tone,
        );
      case HairStyle.covered:
        final cloth = figure.scarfTone;
        // The band underneath shows a little at the forehead.
        _shape(
          canvas,
          Path()
            ..moveTo(106, 84)
            ..quadraticBezierTo(112, 69, 140, 69)
            ..quadraticBezierTo(168, 69, 174, 84)
            ..lineTo(174, 48)
            ..lineTo(106, 48)
            ..close(),
          Color.lerp(cloth, AppColors.ink, 0.22)!,
        );
        _shape(
          canvas,
          Path()
            ..fillType = PathFillType.evenOdd
            ..moveTo(140, 35)
            ..cubicTo(180, 35, 191, 64, 188, 98)
            ..cubicTo(186, 126, 166, 148, 140, 149)
            ..cubicTo(114, 148, 94, 126, 92, 98)
            ..cubicTo(89, 64, 100, 35, 140, 35)
            ..close()
            ..moveTo(140, 62)
            ..cubicTo(162, 62, 172, 78, 172, 98)
            ..cubicTo(172, 120, 158, 135, 140, 135)
            ..cubicTo(122, 135, 108, 120, 108, 98)
            ..cubicTo(108, 78, 118, 62, 140, 62)
            ..close(),
          cloth,
        );
        final fold = _ink
          ..strokeWidth = 2.2
          ..color = _detail(cloth);
        canvas
          ..drawPath(
              Path()
                ..moveTo(150, 43)
                ..quadraticBezierTo(178, 52, 180, 88),
              fold)
          ..drawPath(
              Path()
                ..moveTo(99, 82)
                ..quadraticBezierTo(97, 114, 120, 137),
              fold);
        _shape(canvas, heartPath(const Offset(168, 134), 5.5), AppColors.sun);
      case HairStyle.bald:
        break;
      case HairStyle.quiff:
        _shape(
          canvas,
          Path()
            ..moveTo(104, 88)
            ..cubicTo(98, 66, 100, 52, 108, 44)
            ..cubicTo(108, 20, 150, 12, 168, 24)
            ..cubicTo(180, 30, 184, 60, 176, 88)
            ..quadraticBezierTo(172, 70, 163, 63)
            ..quadraticBezierTo(140, 68, 116, 60)
            ..quadraticBezierTo(108, 70, 104, 88)
            ..close(),
          tone,
        );
        canvas.drawPath(
          Path()
            ..moveTo(122, 44)
            ..quadraticBezierTo(142, 28, 164, 38),
          _ink
            ..color = _detail(tone)
            ..strokeWidth = 2.6,
        );
      case HairStyle.fade:
        // Shaved sides, then a flat block on top.
        _shape(
          canvas,
          Path()
            ..moveTo(106, 84)
            ..quadraticBezierTo(105, 47, 140, 47)
            ..quadraticBezierTo(175, 47, 174, 84)
            ..quadraticBezierTo(168, 64, 140, 64)
            ..quadraticBezierTo(112, 64, 106, 84)
            ..close(),
          Color.lerp(figure.skinTone, tone, 0.45)!,
        );
        _shape(
          canvas,
          Path()
            ..moveTo(109, 62)
            ..lineTo(106, 44)
            ..quadraticBezierTo(107, 29, 122, 29)
            ..quadraticBezierTo(140, 26, 158, 29)
            ..quadraticBezierTo(173, 29, 174, 44)
            ..lineTo(171, 62)
            ..quadraticBezierTo(140, 56, 110, 62)
            ..close(),
          tone,
        );
      case HairStyle.spiky:
        _shape(
          canvas,
          Path()
            ..moveTo(104, 88)
            ..lineTo(93, 58)
            ..lineTo(107, 54)
            ..lineTo(104, 32)
            ..lineTo(122, 40)
            ..lineTo(132, 18)
            ..lineTo(145, 37)
            ..lineTo(162, 21)
            ..lineTo(165, 43)
            ..lineTo(185, 42)
            ..lineTo(178, 62)
            ..lineTo(176, 88)
            ..quadraticBezierTo(171, 72, 163, 65)
            ..lineTo(151, 75)
            ..lineTo(141, 64)
            ..lineTo(128, 75)
            ..lineTo(118, 65)
            ..quadraticBezierTo(108, 74, 104, 88)
            ..close(),
          tone,
        );
      case HairStyle.messy:
        _shape(
          canvas,
          Path()
            ..moveTo(99, 98)
            ..cubicTo(84, 62, 98, 34, 122, 36)
            ..quadraticBezierTo(130, 22, 146, 32)
            ..cubicTo(176, 26, 196, 58, 181, 98)
            ..quadraticBezierTo(174, 88, 173, 76)
            ..quadraticBezierTo(167, 87, 156, 85)
            ..quadraticBezierTo(159, 77, 154, 70)
            ..quadraticBezierTo(147, 86, 131, 84)
            ..quadraticBezierTo(135, 77, 130, 71)
            ..quadraticBezierTo(122, 86, 109, 84)
            ..quadraticBezierTo(106, 92, 99, 98)
            ..close(),
          tone,
        );
      case HairStyle.pixie:
        _shape(
          canvas,
          Path()
            ..moveTo(101, 108)
            ..cubicTo(86, 54, 108, 32, 142, 34)
            ..cubicTo(176, 34, 192, 58, 179, 106)
            ..quadraticBezierTo(171, 96, 171, 78)
            ..quadraticBezierTo(166, 66, 158, 60)
            ..quadraticBezierTo(142, 84, 110, 84)
            ..quadraticBezierTo(110, 98, 101, 108)
            ..close(),
          tone,
        );
      case HairStyle.ponytail:
        _shape(
          canvas,
          Path()
            ..moveTo(105, 90)
            ..quadraticBezierTo(102, 40, 140, 40)
            ..quadraticBezierTo(178, 40, 175, 90)
            ..quadraticBezierTo(170, 66, 152, 60)
            ..quadraticBezierTo(132, 80, 105, 90)
            ..close(),
          tone,
        );
        _shape(
          canvas,
          Path()..addOval(const Rect.fromLTWH(168, 46, 15, 17)),
          AppColors.red,
        );
      case HairStyle.braids || HairStyle.pigtails:
        if (figure.hair == HairStyle.braids) {
          for (final x in const [98.0, 182.0]) {
            for (final y in const [106.0, 120.0, 134.0, 148.0]) {
              _shape(
                canvas,
                Path()
                  ..addOval(Rect.fromCenter(
                      center: Offset(x, y), width: 19, height: 17)),
                tone,
              );
            }
            _shape(canvas, _round(x - 6, 155, 12, 8, 3), AppColors.red);
          }
        }
        _shape(
          canvas,
          Path()
            ..moveTo(102, 100)
            ..quadraticBezierTo(98, 40, 140, 40)
            ..quadraticBezierTo(182, 40, 178, 100)
            ..quadraticBezierTo(172, 72, 140, 60)
            ..quadraticBezierTo(108, 72, 102, 100)
            ..close(),
          tone,
        );
        canvas.drawLine(
            const Offset(140, 42), const Offset(140, 60), _ink..strokeWidth = 2.4);
        if (figure.hair == HairStyle.pigtails) {
          for (final x in const [107.0, 173.0]) {
            _shape(
              canvas,
              Path()
                ..addOval(Rect.fromCenter(
                    center: Offset(x, 58), width: 12, height: 14)),
              AppColors.red,
            );
          }
        }
    }
  }

  void _features(Canvas canvas) {
    final ink = _ink;
    final dot = Paint()..color = AppColors.ink;
    const left = Offset(123, 97);
    const right = Offset(157, 97);

    void arcs(double dip) {
      for (final e in const [left, right]) {
        canvas.drawPath(
          Path()
            ..moveTo(e.dx - 8, e.dy)
            ..quadraticBezierTo(e.dx, e.dy + dip, e.dx + 8, e.dy),
          ink,
        );
      }
    }

    void eyes([double r = 5.4]) {
      final blink = time > 0 && time % 3.7 < 0.13;
      if (blink || pose.eyesShut) return arcs(pose.eyesShut ? -7 : 2);
      for (final e in const [left, right]) {
        canvas.drawOval(
            Rect.fromCenter(center: e, width: r * 1.9, height: r * 2.4), dot);
        canvas.drawCircle(e.translate(1.7, -2.4), r * 0.36,
            Paint()..color = Colors.white);
        canvas.drawCircle(e.translate(-1.5, 2.6), r * 0.18,
            Paint()..color = Colors.white);
      }
    }

    void brows(double inner, double outer) {
      canvas.drawLine(Offset(113, 84 + outer), Offset(128, 84 + inner), ink);
      canvas.drawLine(Offset(167, 84 + outer), Offset(152, 84 + inner), ink);
    }

    void mouth(double curve, [double width = 9]) {
      canvas.drawPath(
        Path()
          ..moveTo(140 - width, 115 - curve / 4)
          ..quadraticBezierTo(140, 115 + curve, 140 + width, 115 - curve / 4),
        ink,
      );
    }

    if (pose.kissing) {
      arcs(-7);
      _shape(canvas, heartPath(const Offset(140, 115), 5.5), AppColors.red);
      return;
    }

    switch (_face) {
      case FaceMood.calm:
        eyes();
        mouth(4, 6);
      case FaceMood.happy:
        eyes();
        mouth(11);
      case FaceMood.excited:
        eyes(6.6);
        brows(-5, -3);
        _shape(
          canvas,
          Path()
            ..moveTo(128, 110)
            ..lineTo(152, 110)
            ..quadraticBezierTo(151, 127, 140, 127)
            ..quadraticBezierTo(129, 127, 128, 110)
            ..close(),
          AppColors.red,
        );
      case FaceMood.tired:
        arcs(1);
        brows(1, 1);
        canvas.drawOval(
            const Rect.fromLTWH(135, 111, 10, 9), Paint()..color = AppColors.red);
        canvas.drawOval(const Rect.fromLTWH(135, 111, 10, 9), ink);
      case FaceMood.sad:
        eyes();
        brows(-4, 3);
        mouth(-8, 8);
      case FaceMood.angry:
        eyes(4.8);
        brows(6, -2);
        mouth(-6, 8);
      case FaceMood.devastated:
        arcs(6);
        brows(-5, 3);
        _shape(
          canvas,
          Path()
            ..moveTo(130, 123)
            ..quadraticBezierTo(140, 105, 150, 123)
            ..quadraticBezierTo(140, 118, 130, 123)
            ..close(),
          AppColors.red,
        );
      case FaceMood.asleep:
        arcs(8);
        mouth(4, 5);
    }
  }

  void _glasses(Canvas canvas) {
    final lens = Paint()..color = const Color(0x40FFFFFF);
    for (final x in const [123.0, 157.0]) {
      canvas.drawCircle(Offset(x, 97), 13, lens);
      canvas.drawCircle(Offset(x, 97), 13, _ink);
    }
    canvas.drawLine(const Offset(136, 96), const Offset(144, 96), _ink);
  }

  void _sunglasses(Canvas canvas) {
    canvas.drawLine(const Offset(108, 92), const Offset(172, 92),
        _ink..strokeWidth = 5);
    for (final x in const [109.0, 143.0]) {
      final lens = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, 88, 28, 20),
        topLeft: const Radius.circular(5),
        topRight: const Radius.circular(5),
        bottomLeft: const Radius.circular(12),
        bottomRight: const Radius.circular(12),
      );
      canvas.drawRRect(lens, Paint()..color = AppColors.ink);
      canvas.drawLine(Offset(x + 7, 100), Offset(x + 13, 92),
          _ink..color = const Color(0x99FFFFFF));
    }
  }

  void _headwear(Canvas canvas) {
    switch (figure.headwear) {
      case Headwear.none:
        break;
      case Headwear.cap:
        _shape(
          canvas,
          Path()
            ..moveTo(97, 72)
            ..quadraticBezierTo(98, 26, 140, 26)
            ..quadraticBezierTo(182, 26, 183, 72)
            ..quadraticBezierTo(140, 58, 97, 72)
            ..close(),
          AppColors.sky,
        );
        _shape(
          canvas,
          Path()
            ..moveTo(92, 70)
            ..quadraticBezierTo(130, 52, 164, 66)
            ..quadraticBezierTo(132, 66, 88, 84)
            ..quadraticBezierTo(82, 76, 92, 70)
            ..close(),
          _lighter(AppColors.sky, 0.3),
        );
        _shape(canvas, heartPath(const Offset(146, 45), 8), Colors.white);
      case Headwear.beanie:
        _shape(
          canvas,
          Path()..addOval(const Rect.fromLTWH(128, 10, 24, 22)),
          Colors.white,
        );
        _shape(
          canvas,
          Path()
            ..moveTo(98, 68)
            ..quadraticBezierTo(98, 26, 140, 26)
            ..quadraticBezierTo(182, 26, 182, 68)
            ..close(),
          AppColors.sun,
        );
        _shape(
          canvas,
          Path()
            ..addRRect(RRect.fromRectAndRadius(
                const Rect.fromLTWH(93, 58, 94, 19), const Radius.circular(9))),
          _lighter(AppColors.sun, 0.45),
        );
        for (var x = 107.0; x < 180; x += 13) {
          canvas.drawLine(Offset(x, 63), Offset(x, 72),
              _ink..color = const Color(0xFFD79A14));
        }
      case Headwear.headphones:
        final band = Path()
          ..moveTo(98, 92)
          ..cubicTo(88, 12, 192, 12, 182, 92);
        canvas.drawPath(band, _ink..strokeWidth = 13);
        canvas.drawPath(
            band,
            _ink
              ..strokeWidth = 7
              ..color = AppColors.blush);
        for (final x in const [87.0, 173.0]) {
          _shape(
            canvas,
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                  Rect.fromLTWH(x, 82, 20, 34), const Radius.circular(10))),
            AppColors.red,
          );
        }
      case Headwear.bow:
        for (final side in const [1.0, -1.0]) {
          _shape(
            canvas,
            Path()
              ..moveTo(166, 44)
              ..quadraticBezierTo(166 + side * 12, 24, 166 + side * 26, 30)
              ..quadraticBezierTo(166 + side * 30, 46, 166 + side * 24, 58)
              ..quadraticBezierTo(166 + side * 10, 58, 166, 44)
              ..close(),
            AppColors.blush,
          );
        }
        _shape(canvas,
            Path()..addOval(const Rect.fromLTWH(159, 36, 14, 15)), AppColors.red);
      case Headwear.flower:
        for (var i = 0; i < 5; i++) {
          _shape(
            canvas,
            Path()
              ..addOval(Rect.fromCircle(
                  center: const Offset(110, 54) +
                      Offset.fromDirection(i * 2 * math.pi / 5 - 1.57, 10),
                  radius: 8)),
            Colors.white,
          );
        }
        _shape(canvas,
            Path()..addOval(const Rect.fromLTWH(104, 48, 12, 12)), AppColors.sun);
      case Headwear.catEars:
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 140 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(9), 46)
              ..lineTo(x(31), 16)
              ..lineTo(x(40), 62)
              ..close(),
            figure.hair == HairStyle.bald ? AppColors.ink : _headTone,
          );
          canvas.drawPath(
            Path()
              ..moveTo(x(19), 44)
              ..lineTo(x(29), 28)
              ..lineTo(x(34), 52)
              ..close(),
            Paint()..color = AppColors.blush,
          );
        }
      case Headwear.backCap:
        _shape(
          canvas,
          Path()
            ..moveTo(97, 74)
            ..quadraticBezierTo(98, 26, 140, 26)
            ..quadraticBezierTo(182, 26, 183, 74)
            ..quadraticBezierTo(140, 60, 97, 74)
            ..close(),
          AppColors.red,
        );
        // The gap above the strap, where the hair shows.
        _shape(
          canvas,
          Path()
            ..moveTo(122, 66)
            ..quadraticBezierTo(124, 46, 140, 46)
            ..quadraticBezierTo(156, 46, 158, 66)
            ..quadraticBezierTo(140, 63, 122, 66)
            ..close(),
          _headTone,
        );
      case Headwear.bucket:
        _shape(
          canvas,
          Path()
            ..moveTo(106, 62)
            ..lineTo(113, 28)
            ..quadraticBezierTo(140, 19, 167, 28)
            ..lineTo(174, 62)
            ..close(),
          const Color(0xFFE8D9C4),
        );
        _shape(
          canvas,
          Path()
            ..moveTo(106, 54)
            ..quadraticBezierTo(140, 46, 174, 54)
            ..lineTo(192, 80)
            ..quadraticBezierTo(140, 60, 88, 80)
            ..close(),
          const Color(0xFFD3BE9F),
        );
      case Headwear.turban:
        const cloth = Color(0xFFEB8A3C);
        _shape(
          canvas,
          Path()
            ..moveTo(97, 82)
            ..cubicTo(84, 34, 112, 13, 140, 13)
            ..cubicTo(168, 13, 196, 34, 183, 82)
            ..quadraticBezierTo(170, 72, 140, 64)
            ..quadraticBezierTo(110, 72, 97, 82)
            ..close(),
          cloth,
        );
        final fold = _ink
          ..color = _detail(cloth)
          ..strokeWidth = 2.6;
        for (final (rise, out) in const [(40.0, 40.0), (28.0, 34.0)]) {
          for (final side in const [1.0, -1.0]) {
            canvas.drawPath(
              Path()
                ..moveTo(140, rise + 4)
                ..quadraticBezierTo(
                    140 + side * 26, rise + 2, 140 + side * out, rise + 24),
              fold,
            );
          }
        }
      case Headwear.hairband:
        final band = Path()
          ..moveTo(103, 78)
          ..cubicTo(106, 34, 174, 34, 177, 78);
        canvas.drawPath(band, _ink..strokeWidth = 13);
        canvas.drawPath(
            band,
            _ink
              ..strokeWidth = 7
              ..color = AppColors.red);
      case Headwear.sunHat:
        const straw = Color(0xFFF3D592);
        _shape(
          canvas,
          Path()
            ..addOval(Rect.fromCenter(
                center: const Offset(140, 62), width: 124, height: 26)),
          straw,
        );
        _shape(
          canvas,
          Path()
            ..moveTo(107, 60)
            ..cubicTo(106, 14, 174, 14, 173, 60)
            ..quadraticBezierTo(140, 70, 107, 60)
            ..close(),
          straw,
        );
        _shape(
          canvas,
          Path()
            ..moveTo(107, 48)
            ..quadraticBezierTo(140, 58, 173, 48)
            ..lineTo(173, 60)
            ..quadraticBezierTo(140, 70, 107, 60)
            ..close(),
          AppColors.red,
        );
      case Headwear.party:
        final cone = Path()
          ..moveTo(140, 6)
          ..quadraticBezierTo(157, 34, 169, 56)
          ..quadraticBezierTo(140, 68, 111, 56)
          ..quadraticBezierTo(123, 34, 140, 6)
          ..close();
        _shape(canvas, cone, AppColors.sky);
        canvas
          ..save()
          ..clipPath(cone);
        for (final y in const [22.0, 40.0, 58.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(108, y + 4)
              ..quadraticBezierTo(140, y + 14, 172, y - 6),
            _ink
              ..color = AppColors.sun
              ..strokeWidth = 7,
          );
        }
        canvas
          ..restore()
          ..drawPath(cone, _ink);
        _shape(
          canvas,
          Path()
            ..addOval(Rect.fromCircle(center: const Offset(140, 8), radius: 8)),
          AppColors.red,
        );
      case Headwear.tiara:
        _shape(
          canvas,
          Path()
            ..moveTo(112, 54)
            ..lineTo(108, 30)
            ..lineTo(125, 39)
            ..lineTo(140, 18)
            ..lineTo(155, 39)
            ..lineTo(172, 30)
            ..lineTo(168, 54)
            ..quadraticBezierTo(140, 42, 112, 54)
            ..close(),
          AppColors.sun,
        );
        _shape(canvas, heartPath(const Offset(140, 36), 5), AppColors.red);
    }
  }

  // Held thing -----------------------------------------------------------

  void _hand(Canvas canvas) {
    final hand = _outerHand;
    void fist() {
      canvas.drawCircle(hand, 9.5, Paint()..color = figure.skinTone);
      canvas.drawCircle(hand, 9.5, _ink);
    }

    if (figure.held == HeldThing.nothing) return;
    canvas.save();
    canvas.translate(hand.dx - 210, hand.dy - 200);
    _drawThing(canvas, figure.held);
    canvas.restore();
    fist();
  }

  /// The thing alone, for pickers. Drawn inside [thingBox].
  void paintThing(Canvas canvas) => _drawThing(canvas, figure.held);

  Path _round(double x, double y, double w, double h, double r) => Path()
    ..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

  void _animalFace(Canvas canvas, Offset c) {
    final dot = Paint()..color = AppColors.ink;
    canvas.drawCircle(c.translate(-7, -1), 2.4, dot);
    canvas.drawCircle(c.translate(7, -1), 2.4, dot);
    canvas.drawPath(heartPath(c.translate(0, 5), 2.6), Paint()..color = AppColors.red);
  }

  void _drawThing(Canvas canvas, HeldThing thing) {
    switch (thing) {
      case HeldThing.flower:
        canvas.drawLine(
          const Offset(210, 200),
          const Offset(210, 138),
          _ink
            ..color = AppColors.leaf
            ..strokeWidth = 5,
        );
        for (final c in const [
          Offset(198, 128), Offset(222, 128), Offset(210, 116), //
          Offset(210, 140),
        ]) {
          _shape(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: 10)),
              AppColors.red);
        }
        _shape(
          canvas,
          Path()
            ..addOval(
                Rect.fromCircle(center: const Offset(210, 128), radius: 7)),
          AppColors.sun,
        );
      case HeldThing.cup:
        canvas.drawPath(
          Path()
            ..moveTo(230, 168)
            ..quadraticBezierTo(246, 170, 230, 186),
          _ink,
        );
        _shape(
          canvas,
          Path()
            ..moveTo(192, 160)
            ..lineTo(231, 160)
            ..lineTo(231, 188)
            ..quadraticBezierTo(231, 199, 211, 199)
            ..quadraticBezierTo(192, 199, 192, 188)
            ..close(),
          Colors.white,
        );
        final steam = _ink..color = Colors.white;
        for (final x in const [204.0, 219.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 152)
              ..quadraticBezierTo(x - 6, 144, x, 136),
            steam,
          );
        }
      case HeldThing.book:
        _shape(
          canvas,
          Path()
            ..moveTo(210, 156)
            ..quadraticBezierTo(196, 146, 180, 152)
            ..lineTo(180, 192)
            ..quadraticBezierTo(196, 186, 210, 196)
            ..quadraticBezierTo(224, 186, 240, 192)
            ..lineTo(240, 152)
            ..quadraticBezierTo(224, 146, 210, 156)
            ..close(),
          Colors.white,
        );
        canvas.drawLine(const Offset(210, 156), const Offset(210, 196), _ink);
        for (final y in const [164.0, 174.0]) {
          canvas.drawLine(Offset(187, y), Offset(202, y + 2), _ink..strokeWidth = 2);
          canvas.drawLine(Offset(218, y + 2), Offset(233, y), _ink..strokeWidth = 2);
        }
      case HeldThing.camera:
        _shape(
          canvas,
          Path()
            ..addRRect(RRect.fromRectAndRadius(
                const Rect.fromLTWH(200, 152, 20, 12),
                const Radius.circular(3))),
          AppColors.red,
        );
        _shape(
          canvas,
          Path()
            ..addRRect(RRect.fromRectAndRadius(
                const Rect.fromLTWH(182, 160, 56, 36),
                const Radius.circular(6))),
          Colors.white,
        );
        _shape(
          canvas,
          Path()
            ..addOval(
                Rect.fromCircle(center: const Offset(210, 178), radius: 12)),
          const Color(0xFF7FC8FF),
        );
      case HeldThing.plant:
        for (final end in const [
          Offset(190, 134), Offset(210, 122), Offset(230, 134), //
        ]) {
          _shape(
            canvas,
            Path()
              ..moveTo(210, 170)
              ..quadraticBezierTo(end.dx - 12, end.dy + 14, end.dx, end.dy)
              ..quadraticBezierTo(end.dx + 12, end.dy + 14, 210, 170)
              ..close(),
            AppColors.leaf,
          );
        }
        _shape(
          canvas,
          Path()
            ..moveTo(193, 166)
            ..lineTo(227, 166)
            ..lineTo(222, 200)
            ..lineTo(198, 200)
            ..close(),
          const Color(0xFFD8703A),
        );
      case HeldThing.controller:
        _shape(
          canvas,
          Path()
            ..moveTo(190, 160)
            ..lineTo(230, 160)
            ..quadraticBezierTo(243, 162, 246, 188)
            ..quadraticBezierTo(244, 202, 231, 190)
            ..lineTo(224, 184)
            ..lineTo(196, 184)
            ..lineTo(189, 190)
            ..quadraticBezierTo(176, 202, 174, 188)
            ..quadraticBezierTo(177, 162, 190, 160)
            ..close(),
          Colors.white,
        );
        canvas.drawLine(const Offset(186, 173), const Offset(198, 173), _ink);
        canvas.drawLine(const Offset(192, 167), const Offset(192, 179), _ink);
        canvas.drawCircle(
            const Offset(225, 169), 3.6, Paint()..color = AppColors.red);
        canvas.drawCircle(
            const Offset(232, 177), 3.6, Paint()..color = AppColors.sky);
      case HeldThing.laptop:
        _shape(canvas, _round(178, 142, 64, 44, 6), const Color(0xFFC9C6DA));
        _shape(canvas, _round(184, 148, 52, 32, 3), AppColors.morning);
        canvas.drawPath(heartPath(const Offset(210, 164), 8),
            Paint()..color = AppColors.red);
        _shape(canvas, _round(172, 186, 76, 10, 5), const Color(0xFFE6E3F1));
      case HeldThing.phone:
        _shape(canvas, _round(195, 142, 32, 56, 7), AppColors.ink);
        canvas.drawPath(_round(199, 148, 24, 42, 3), Paint()..color = AppColors.blush);
        canvas.drawPath(heartPath(const Offset(211, 168), 7),
            Paint()..color = Colors.white);
      case HeldThing.boba:
        canvas.drawLine(const Offset(213, 150), const Offset(219, 122),
            _ink..strokeWidth = 9);
        canvas.drawLine(
            const Offset(213, 150),
            const Offset(219, 122),
            _ink
              ..strokeWidth = 4
              ..color = AppColors.red);
        _shape(
          canvas,
          Path()
            ..moveTo(192, 150)
            ..lineTo(230, 150)
            ..lineTo(225, 200)
            ..lineTo(197, 200)
            ..close(),
          const Color(0xFFF3D3B0),
        );
        _shape(canvas, _round(188, 144, 46, 9, 4), Colors.white);
        for (final c in const [
          Offset(203, 193), Offset(211, 194), Offset(219, 193), //
          Offset(207, 185), Offset(216, 185),
        ]) {
          canvas.drawCircle(c, 3.6, Paint()..color = const Color(0xFF4B2A2A));
        }
      case HeldThing.guitar:
        canvas.save();
        canvas.translate(210, 178);
        canvas.rotate(0.35);
        canvas.translate(-210, -178);
        _shape(canvas, _round(206, 112, 9, 52, 3), const Color(0xFF7A4A2E));
        _shape(canvas, _round(203, 104, 15, 14, 4), const Color(0xFF7A4A2E));
        final body = Path.combine(
          PathOperation.union,
          Path()..addOval(const Rect.fromLTWH(192, 152, 37, 30)),
          Path()..addOval(const Rect.fromLTWH(186, 170, 49, 38)),
        );
        _shape(canvas, body, const Color(0xFFF0A04B));
        canvas.drawCircle(
            const Offset(210.5, 178), 7, Paint()..color = AppColors.ink);
        canvas.drawLine(const Offset(203, 196), const Offset(218, 196), _ink);
        canvas.restore();
      case HeldThing.ball:
        const c = Offset(212, 176);
        final ball = Path()..addOval(Rect.fromCircle(center: c, radius: 23));
        canvas.drawPath(ball, Paint()..color = Colors.white);
        canvas.save();
        canvas.clipPath(ball);
        for (var i = 0; i < 5; i++) {
          final a = i * 2 * math.pi / 5 - math.pi / 2;
          canvas.drawLine(c, c + Offset.fromDirection(a, 23), _ink);
          canvas.drawCircle(c + Offset.fromDirection(a, 23), 7,
              Paint()..color = AppColors.ink);
        }
        canvas.drawCircle(c, 8, Paint()..color = AppColors.ink);
        canvas.restore();
        canvas.drawPath(ball, _ink);
      case HeldThing.teddy:
        const fur = Color(0xFFD69A62);
        for (final x in const [197.0, 225.0]) {
          _shape(canvas,
              Path()..addOval(Rect.fromCircle(center: Offset(x, 143), radius: 7)), fur);
        }
        _shape(canvas, Path()..addOval(const Rect.fromLTWH(192, 166, 38, 38)), fur);
        for (final x in const [190.0, 232.0]) {
          _shape(canvas,
              Path()..addOval(Rect.fromCircle(center: Offset(x, 177), radius: 6.5)), fur);
        }
        _shape(canvas, Path()..addOval(const Rect.fromLTWH(191, 139, 40, 35)), fur);
        _animalFace(canvas, const Offset(211, 157));
      case HeldThing.cat:
        const fur = Color(0xFFF7B267);
        _shape(canvas, Path()..addOval(const Rect.fromLTWH(191, 164, 40, 40)), fur);
        for (final side in const [1.0, -1.0]) {
          double x(double v) => 211 + side * v;
          _shape(
            canvas,
            Path()
              ..moveTo(x(5), 143)
              ..lineTo(x(18), 128)
              ..lineTo(x(20), 151)
              ..close(),
            fur,
          );
        }
        _shape(canvas, Path()..addOval(const Rect.fromLTWH(190, 139, 42, 33)), fur);
        _animalFace(canvas, const Offset(211, 155));
        for (final side in const [1.0, -1.0]) {
          for (final y in const [157.0, 162.0]) {
            canvas.drawLine(Offset(211 + side * 12, y),
                Offset(211 + side * 25, y - 2), _ink..strokeWidth = 1.8);
          }
        }
      case HeldThing.balloon:
        final sway = time == 0 ? 0.0 : 4 * math.sin(time * 1.7);
        canvas.drawPath(
          Path()
            ..moveTo(210, 200)
            ..quadraticBezierTo(204, 170, 214 + sway, 142),
          _ink..strokeWidth = 2,
        );
        _shape(canvas, heartPath(Offset(214 + sway, 122), 19), AppColors.red);
        canvas.drawLine(Offset(203 + sway, 116), Offset(207 + sway, 110),
            _ink..color = Colors.white);
      case HeldThing.nothing:
        break;
    }
  }

  // Feelings -------------------------------------------------------------

  /// 0 to 1, repeating, for one of several floating copies.
  double _loop(double seconds, double shift) => (time / seconds + shift) % 1;

  Paint _faded(Color color, double life) =>
      Paint()..color = color.withValues(alpha: math.sin(life * math.pi));

  void _feelings(Canvas canvas) {
    if (pose.face != null || pose.kissing || pose.wrap > 0.5) return;
    switch (mood) {
      case FaceMood.calm:
        break;
      case FaceMood.happy:
        final life = _loop(3.2, 0.45);
        canvas.drawPath(
          heartPath(Offset(92 + 6 * math.sin(life * 6), 46 - 30 * life), 7),
          _faded(AppColors.red, life),
        );
      case FaceMood.excited:
        for (final (i, c) in const [
          Offset(84, 40), Offset(200, 34), Offset(76, 84), Offset(206, 82), //
        ].indexed) {
          final life = _loop(1.1, 0.3 + i * 0.27);
          canvas.drawPath(starPath(c, 5 + 7 * life), _faded(AppColors.sun, life));
          canvas.drawPath(
              starPath(c, 5 + 7 * life),
              _ink
                ..strokeWidth = 1.6
                ..color = AppColors.ink
                    .withValues(alpha: math.sin(life * math.pi)));
        }
      case FaceMood.tired:
        final life = _loop(3.4, 0.5);
        final puff = _faded(Colors.white, life);
        final x = 196 + 16 * life, y = 66 - 18 * life;
        canvas.drawCircle(Offset(x, y), 6 + 3 * life, puff);
        canvas.drawCircle(Offset(x + 9, y - 5), 4 + 2 * life, puff);
      case FaceMood.sad:
        _cloud(canvas, drops: 3);
      case FaceMood.angry:
        for (final side in const [1.0, -1.0]) {
          final life = _loop(0.9, side > 0 ? 0.35 : 0.8);
          canvas.drawCircle(
            Offset(140 + side * (48 + 16 * life), 62 - 14 * life),
            4 + 6 * life,
            _faded(Colors.white, life),
          );
        }
        final cross = _ink
          ..color = AppColors.red
          ..strokeWidth = 3.6;
        final k = time == 0 ? 1.0 : 1 + 0.14 * math.sin(time * 9);
        for (final (a, b) in const [
          (Offset(-7, -2), Offset(-2, -7)), (Offset(2, -7), Offset(7, -2)), //
          (Offset(7, 2), Offset(2, 7)), (Offset(-2, 7), Offset(-7, 2)),
        ]) {
          canvas.drawLine(const Offset(186, 40) + a * k,
              const Offset(186, 40) + b * k, cross);
        }
      case FaceMood.devastated:
        _cloud(canvas, drops: 0);
        for (final side in const [1.0, -1.0]) {
          for (final shift in const [0.25, 0.75]) {
            final life = _loop(0.9, shift + (side > 0 ? 0.2 : 0));
            _drop(canvas, Offset(140 + side * (20 + 10 * life), 104 + 34 * life),
                5.2, life);
          }
        }
      case FaceMood.asleep:
        for (final shift in const [0.2, 0.55, 0.9]) {
          final life = _loop(3.6, shift);
          final at = Offset(178 + 26 * life, 52 - 44 * life);
          final s = 4 + 6 * life;
          final alpha = math.sin(life * math.pi);
          final z = Path()
            ..moveTo(at.dx - s, at.dy - s)
            ..lineTo(at.dx + s, at.dy - s)
            ..lineTo(at.dx - s, at.dy + s)
            ..lineTo(at.dx + s, at.dy + s);
          canvas.drawPath(
              z,
              _ink
                ..strokeWidth = 7
                ..color = AppColors.ink.withValues(alpha: alpha));
          canvas.drawPath(
              z,
              _ink
                ..strokeWidth = 3.4
                ..color = Colors.white.withValues(alpha: alpha));
        }
    }
  }

  void _drop(Canvas canvas, Offset at, double r, double life) => canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - r * 1.5)
          ..quadraticBezierTo(at.dx + r * 1.5, at.dy + r, at.dx, at.dy + r)
          ..quadraticBezierTo(
              at.dx - r * 1.5, at.dy + r, at.dx, at.dy - r * 1.5)
          ..close(),
        _faded(AppColors.sky, life),
      );

  void _cloud(Canvas canvas, {required int drops}) {
    final drift = time == 0 ? 0.0 : 5 * math.sin(time * 0.9);
    for (var i = 0; i < drops; i++) {
      final life = _loop(1.2, 0.3 + i / drops);
      _drop(canvas, Offset(176 + drift + i * 13, 40 + 30 * life), 4, life);
    }
    var cloud = Path();
    for (final (dx, dy, r) in const [
      (0.0, 0.0, 12.0), (15.0, -6.0, 14.0), (31.0, 0.0, 12.0), //
    ]) {
      cloud = Path.combine(
        PathOperation.union,
        cloud,
        Path()
          ..addOval(Rect.fromCircle(
              center: Offset(174 + drift + dx, 26 + dy), radius: r)),
      );
    }
    _shape(canvas, cloud, const Color(0xFFB9B4D6));
  }
}

/// One person, still, scaled to fit. [crop] shows part of them.
class FigurePainter extends CustomPainter {
  const FigurePainter({
    required this.figure,
    required this.clothes,
    this.mood = FaceMood.calm,
    this.crop = FigureArt.box,
    this.thingOnly = false,
  });

  final Figure figure;
  final Clothes clothes;
  final FaceMood mood;
  final Rect crop;

  /// Draws only what they hold.
  final bool thingOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / crop.width, size.height / crop.height);
    canvas.save();
    if (crop != FigureArt.box) canvas.clipRect(Offset.zero & size);
    canvas.translate(
      size.width / 2 - crop.center.dx * scale,
      size.height - crop.bottom * scale,
    );
    canvas.scale(scale);
    // A close-up shows the face alone. Raised hands and clouds would only
    // show as cut-off pieces.
    final whole = crop == FigureArt.box;
    final pose = moodPose(mood, 0);
    final art = FigureArt(
      figure: figure,
      clothes: clothes,
      mood: mood,
      pose: whole ? pose : FigurePose(tilt: pose.tilt, blush: pose.blush),
    );
    thingOnly
        ? art.paintThing(canvas)
        : art.paint(canvas, shadow: whole, feelings: whole);
    canvas.restore();
  }

  @override
  bool shouldRepaint(FigurePainter old) =>
      old.figure != figure ||
      old.clothes != clothes ||
      old.mood != mood ||
      old.crop != crop ||
      old.thingOnly != thingOnly;
}

class FigureHead extends StatelessWidget {
  const FigureHead({
    super.key,
    required this.figure,
    required this.clothes,
    this.mood = FaceMood.calm,
    this.size = 64,
  });

  final Figure figure;
  final Clothes clothes;
  final FaceMood mood;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: FigurePainter(
          figure: figure,
          clothes: clothes,
          mood: mood,
          crop: FigureArt.headBox,
        ),
      );
}
