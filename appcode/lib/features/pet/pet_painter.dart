import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../figure/presentation/figure_painter.dart' show heartPath, starPath;
import 'pet.dart';
import 'pet_pose.dart';

/// The pet at one stage of its life, standing on (0, 0) and facing us.
///
/// Drawn like the two of them: flat colour, plum outline. Bigger every stage,
/// and never taller than [tallest].
class PetArt {
  const PetArt({
    required this.kind,
    required this.stage,
    PetMood mood = PetMood.content,
    this.time = 0,
    this.pose = const PetPose(),
  }) : _mood = mood;

  final PetKind kind;
  final int stage;
  final PetMood _mood;

  /// Seconds, for blinking and wagging. 0 holds still.
  final double time;
  final PetPose pose;

  PetMood get mood => pose.mood ?? _mood;

  /// Turning on the spot, seen from the front. Never quite edge on.
  double get _facing {
    final seen = math.cos(pose.turns * 2 * math.pi);
    return seen.abs() < 0.22 ? 0.22 : seen;
  }

  static const tallest = 104.0;
  static const width = 96.0;

  Paint get _ink => Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas canvas, Path path, Color fill) => canvas
    ..drawPath(path, Paint()..color = fill)
    ..drawPath(path, _ink);

  Path _oval(double x, double y, double w, double h) =>
      Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));

  double _wave(double speed, [double shift = 0]) =>
      time == 0 ? 0 : math.sin(time * speed + shift);

  void paint(Canvas canvas, {bool shadow = true}) {
    if (shadow) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(pose.x, 1),
          width:
              (stage == 1 ? 46 : 40 + stage * 5) *
              (1 - pose.hop.clamp(0, 60) / 80),
          height: 9,
        ),
        Paint()..color = const Color(0x2E3B1B3F),
      );
    }
    canvas
      ..save()
      ..translate(pose.x, -pose.hop)
      ..rotate(pose.lean)
      ..scale(
        _facing * (1 + pose.squash * 0.6),
        1 - pose.squash,
      );
    if (time != 0) {
      // Breathing, from the ground up.
      canvas.scale(1 - 0.012 * _wave(2.4), 1 + 0.018 * _wave(2.4));
    }
    if (kind == PetKind.tree) {
      _tree(canvas);
    } else if (stage == 1) {
      _newborn(canvas);
    } else {
      _animal(canvas);
    }
    if (stage == petStages) _sparkles(canvas);
    canvas.restore();
    if (kind == PetKind.tree) _falling(canvas);
  }

  /// An arm with a pale paw at the end, for when it does more than stand.
  void _limb(Canvas canvas, Offset from, Offset to, double thick, double paw) {
    final arm = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(
        (from.dx + to.dx) / 2 + (to.dx - from.dx) * 0.3,
        (from.dy + to.dy) / 2 + 3,
        to.dx,
        to.dy,
      );
    canvas
      ..drawPath(arm, _ink..strokeWidth = thick + 5)
      ..drawPath(
        arm,
        Paint()
          ..color = _fur
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = thick,
      );
    _shape(canvas, _oval(to.dx, to.dy, paw, paw * 0.9), _pale);
  }

  /// Paws that are off the ground: waving, or over the eyes.
  void _pawsUp(Canvas canvas, Offset head, double w, double h, double rx) {
    for (final (side, up) in [(-1.0, pose.left), (1.0, pose.right)]) {
      final far = math.max(up, pose.shy);
      if (far < 0.05) continue;
      final shoulder = Offset(side * w * 0.26, -h * 0.5);
      final rest = Offset(side * w * 0.2, -4.5);
      final high = pose.shy > up
          ? head + Offset(side * rx * 0.42, 0)
          : Offset(side * (w * 0.5 + 9), -h - 4);
      _limb(
        canvas,
        shoulder,
        Offset.lerp(rest, high, far)!,
        w * 0.17,
        pose.shy > up ? rx * 0.66 : w * 0.31,
      );
    }
  }

  /// Three letters rising from a sleeping head.
  void _snooze(Canvas canvas, Offset at) {
    for (var i = 0; i < 3; i++) {
      final life = time == 0 ? 0.3 + i * 0.25 : (time / 3 + i / 3) % 1;
      final s = 3.5 + 4 * life;
      final z = at + Offset(5 + 13 * life + 3 * math.sin(life * 6), -24 * life);
      canvas.drawPath(
        Path()
          ..moveTo(z.dx - s / 2, z.dy - s / 2)
          ..lineTo(z.dx + s / 2, z.dy - s / 2)
          ..lineTo(z.dx - s / 2, z.dy + s / 2)
          ..lineTo(z.dx + s / 2, z.dy + s / 2),
        _ink
          ..color = Colors.white.withValues(alpha: math.sin(life * math.pi))
          ..strokeWidth = 2,
      );
    }
  }

  // Dog and cat ------------------------------------------------------------

  bool get _dog => kind == PetKind.dog;
  Color get _fur => _dog ? const Color(0xFFE8AE72) : const Color(0xFFCDBFEA);
  Color get _dark => _dog ? const Color(0xFFA9683A) : const Color(0xFFA594D3);
  static const _pale = Color(0xFFFFF4E6);

  /// Only a sleepy head over the edge of a blanket.
  void _newborn(Canvas canvas) {
    const basket = Color(0xFFD9A066);
    _shape(
      canvas,
      Path()
        ..moveTo(-25, -20)
        ..quadraticBezierTo(-25, -36, 0, -36)
        ..quadraticBezierTo(25, -36, 25, -20)
        ..close(),
      AppColors.blush,
    );
    // It wakes up and pops out when something happens.
    final up = pose.awake ? 6.0 : 0.0;
    _head(
      canvas,
      Offset(0, -33 - up + pose.nod * 0.6),
      15.5,
      13.5,
      asleep: !pose.awake || pose.shut,
    );
    if (pose.asleep) _snooze(canvas, const Offset(14, -44));
    _shape(
      canvas,
      Path()
        ..moveTo(-29, -20)
        ..quadraticBezierTo(0, -12, 29, -20)
        ..lineTo(24, -4)
        ..quadraticBezierTo(23, 0, 18, 0)
        ..lineTo(-18, 0)
        ..quadraticBezierTo(-23, 0, -24, -4)
        ..close(),
      basket,
    );
    canvas.drawPath(heartPath(const Offset(0, -8), 5), Paint()..color = _pale);
    for (final (side, far) in [(-1.0, pose.left), (1.0, pose.right)]) {
      final paw = math.max(far, pose.shy);
      if (paw < 0.05) continue;
      final high = pose.shy > far
          ? Offset(side * 6.5, -39)
          : Offset(side * 25, -39);
      final at = Offset.lerp(Offset(side * 13, -17), high, paw)!;
      _shape(canvas, _oval(at.dx, at.dy, 11, 10), _pale);
    }
  }

  void _animal(Canvas canvas) {
    final (double wide, double tall, double rx, double ry) = switch (stage) {
      2 => (33, 25, 19.5, 17),
      3 => (37, 32, 21, 18),
      4 => (43, 40, 23, 19.5),
      _ => (45, 43, 24, 20.5),
    };
    final w = wide * (1 + 0.2 * pose.lie), h = tall * (1 - 0.46 * pose.lie);
    final head = Offset(0, -h - ry * 0.62 + pose.nod);

    if (stage == petStages) {
      // A cape, because they earned it.
      _shape(
        canvas,
        Path()
          ..moveTo(-w * 0.34, -h * 0.98)
          ..quadraticBezierTo(-w * 0.95, -h * 0.4, -w * 0.86, -3)
          ..quadraticBezierTo(0, -10, w * 0.86, -3)
          ..quadraticBezierTo(w * 0.95, -h * 0.4, w * 0.34, -h * 0.98)
          ..close(),
        AppColors.red,
      );
    }
    _tail(canvas, w, h);

    // Body, front legs, and a pale chest.
    _shape(
      canvas,
      Path()
        ..moveTo(-w * 0.3, -h)
        ..cubicTo(-w * 0.44, -h * 0.6, -w * 0.62, -h * 0.35, -w * 0.5, -6)
        ..quadraticBezierTo(-w * 0.46, 0, -w * 0.3, 0)
        ..lineTo(w * 0.3, 0)
        ..quadraticBezierTo(w * 0.46, 0, w * 0.5, -6)
        ..cubicTo(w * 0.62, -h * 0.35, w * 0.44, -h * 0.6, w * 0.3, -h)
        ..close(),
      _fur,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-w * 0.17, -h * 0.98)
        ..quadraticBezierTo(-w * 0.26, -h * 0.5, 0, -h * 0.36)
        ..quadraticBezierTo(w * 0.26, -h * 0.5, w * 0.17, -h * 0.98)
        ..close(),
      Paint()..color = _pale,
    );
    for (final side in const [-1.0, 1.0]) {
      final x = side * w * 0.17;
      canvas.drawLine(
        Offset(x + side * w * 0.13, -h * 0.4),
        Offset(x + side * w * 0.13, -8),
        _ink..strokeWidth = 2.2,
      );
      final up = math.max(side < 0 ? pose.left : pose.right, pose.shy);
      if (up >= 0.05) continue;
      _shape(
        canvas,
        _oval(x + side * 6 * pose.lie, -4.5, w * 0.32, 9.5),
        _pale,
      );
    }

    if (stage >= 3) _collar(canvas, w, h);
    _head(canvas, head, rx, ry, asleep: pose.shut);
    _pawsUp(canvas, head, w, h, rx);
    if (pose.asleep) _snooze(canvas, head + Offset(rx, -ry * 0.8));
    if (stage == petStages) _crown(canvas, head.translate(0, -ry * 0.86));
  }

  void _tail(Canvas canvas, double w, double h) {
    final lively = mood == PetMood.happy;
    canvas
      ..save()
      ..translate(w * 0.4, -7);
    if (_dog) {
      canvas.rotate(
        mood == PetMood.lonely ? 0.75 : _wave(lively ? 11 : 3) * (lively ? 0.3 : 0.08),
      );
      _shape(
        canvas,
        Path()
          ..moveTo(-6, 2)
          ..quadraticBezierTo(h * 0.36, 0, h * 0.4, -h * 0.52)
          ..quadraticBezierTo(h * 0.62, -h * 0.3, h * 0.5, 0)
          ..quadraticBezierTo(h * 0.36, 11, -6, 7)
          ..close(),
        _fur,
      );
    } else {
      canvas.rotate(_wave(1.8) * 0.09 + (mood == PetMood.lonely ? 0.7 : 0));
      final curl = Path()
        ..moveTo(-4, 1)
        ..cubicTo(h * 0.55, 6, h * 0.12, -h * 0.62, h * 0.46, -h * 0.86);
      canvas
        ..drawPath(curl, _ink..strokeWidth = 12)
        ..drawPath(
          curl,
          Paint()
            ..color = _fur
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 6.8,
        );
    }
    canvas.restore();
  }

  void _collar(Canvas canvas, double w, double h) {
    if (stage >= 4) {
      // Grown up enough for a scarf.
      _shape(
        canvas,
        Path()
          ..moveTo(-w * 0.36, -h * 0.98)
          ..quadraticBezierTo(0, -h * 0.76, w * 0.36, -h * 0.98)
          ..lineTo(w * 0.32, -h * 0.8)
          ..lineTo(3, -h * 0.46)
          ..quadraticBezierTo(0, -h * 0.43, -3, -h * 0.46)
          ..lineTo(-w * 0.32, -h * 0.8)
          ..close(),
        stage == petStages ? AppColors.sun : AppColors.sky,
      );
      canvas.drawPath(
        heartPath(Offset(0, -h * 0.67), 4.4),
        Paint()..color = Colors.white,
      );
      return;
    }
    _shape(
      canvas,
      Path()
        ..moveTo(-w * 0.35, -h * 0.98)
        ..quadraticBezierTo(0, -h * 0.72, w * 0.35, -h * 0.98)
        ..lineTo(w * 0.36, -h * 0.82)
        ..quadraticBezierTo(0, -h * 0.55, -w * 0.36, -h * 0.82)
        ..close(),
      AppColors.red,
    );
    _shape(canvas, heartPath(Offset(0, -h * 0.55), 5.5), AppColors.sun);
  }

  void _head(
    Canvas canvas,
    Offset at,
    double rx,
    double ry, {
    bool asleep = false,
  }) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(
        pose.tilt +
            (mood == PetMood.lonely && !asleep ? 0.05 : _wave(1.3) * 0.03),
      );
    if (!_dog) {
      for (final side in const [-1.0, 1.0]) {
        Path ear(double inset) => Path()
          ..moveTo(side * (rx * 0.18 + inset), -ry * 0.78 + inset * 0.4)
          ..lineTo(
            side * (rx * (0.78 + 0.5 * pose.ears) - inset * 0.1),
            -ry * (1.72 - 0.72 * pose.ears) + inset * (2 - pose.ears),
          )
          ..lineTo(side * (rx * 0.98 - inset), -ry * 0.24 - inset * 0.6)
          ..close();
        _shape(canvas, ear(0), _fur);
        canvas.drawPath(ear(3.6), Paint()..color = AppColors.blush);
      }
    }
    _shape(canvas, _oval(0, 0, rx * 2, ry * 2), _fur);
    if (_dog) {
      // One dark patch, so it looks like a dog somebody knows.
      canvas
        ..save()
        ..clipPath(_oval(0, 0, rx * 2 - 2.8, ry * 2 - 2.8))
        ..drawOval(
          Rect.fromCenter(
            center: Offset(rx * 0.52, -ry * 0.24),
            width: rx * 0.98,
            height: ry * 1.12,
          ),
          Paint()..color = _pale,
        )
        ..restore();
    } else {
      for (final x in const [-0.2, 0.0, 0.2]) {
        canvas.drawLine(
          Offset(rx * x, -ry * 0.86),
          Offset(rx * x * 0.8, -ry * (x == 0 ? 0.5 : 0.58)),
          _ink
            ..color = _dark
            ..strokeWidth = 2.8,
        );
      }
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, ry * 0.44),
        width: rx * 0.98,
        height: ry * 0.8,
      ),
      Paint()..color = _pale,
    );
    if (_dog) {
      final lift = mood == PetMood.happy ? _wave(11) * 0.05 : 0.0;
      for (final side in const [-1.0, 1.0]) {
        canvas
          ..save()
          ..translate(side * rx * 0.74, -ry * 0.62)
          ..rotate(-side * (0.12 + lift) + side * 0.3 * pose.ears);
        _shape(
          canvas,
          Path()
            ..moveTo(-side * rx * 0.24, -ry * 0.16)
            ..quadraticBezierTo(side * rx * 0.34, -ry * 0.36, side * rx * 0.46,
                ry * 0.36)
            ..quadraticBezierTo(side * rx * 0.5, ry * 1.2, side * rx * 0.1,
                ry * 1.12)
            ..quadraticBezierTo(-side * rx * 0.14, ry * 0.9, -side * rx * 0.24,
                -ry * 0.16)
            ..close(),
          _dark,
        );
        canvas.restore();
      }
    }
    canvas.translate(pose.look * rx * 0.24, 0);
    _face(canvas, rx, ry, asleep: asleep);
    canvas.restore();
  }

  void _face(Canvas canvas, double rx, double ry, {required bool asleep}) {
    final eyeX = rx * 0.42, eyeY = -ry * 0.02;
    final line = _ink..strokeWidth = 2.4;
    final blink = time != 0 && (time + stage * 0.7) % 3.6 < 0.13;
    for (final side in const [-1.0, 1.0]) {
      final eye = Offset(side * eyeX, eyeY);
      if (asleep || blink) {
        canvas.drawArc(
          Rect.fromCenter(center: eye, width: 8, height: 6),
          0.2,
          math.pi - 0.4,
          false,
          line,
        );
      } else if (mood == PetMood.happy) {
        canvas.drawArc(
          Rect.fromCenter(center: eye.translate(0, 1.5), width: 8.6, height: 8),
          math.pi + 0.15,
          math.pi - 0.3,
          false,
          line,
        );
      } else {
        _eye(canvas, eye);
        if (mood == PetMood.lonely) {
          canvas.drawLine(
            eye.translate(-side * 4, -8.5),
            eye.translate(side * 4, -6),
            line,
          );
        }
      }
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(side * rx * 0.7, ry * 0.36),
          width: 7,
          height: 4.6,
        ),
        Paint()..color = const Color(0xB3FF8FB0),
      );
    }
    final nose = Offset(0, ry * 0.26);
    if (_dog) {
      canvas.drawOval(
        Rect.fromCenter(center: nose, width: 7.4, height: 5.4),
        Paint()..color = AppColors.ink,
      );
    } else {
      canvas.drawPath(heartPath(nose, 3.1), Paint()..color = AppColors.red);
      for (final side in const [-1.0, 1.0]) {
        for (final drop in const [0.0, 4.4]) {
          canvas.drawLine(
            Offset(side * rx * 0.62, ry * 0.42 + drop),
            Offset(side * rx * 1.08, ry * 0.34 + drop * 1.3),
            _ink..strokeWidth = 1.7,
          );
        }
      }
    }
    final mouth = nose.translate(0, 3);
    if (asleep) return;
    if (mood == PetMood.lonely || mood == PetMood.hungry) {
      canvas.drawArc(
        Rect.fromCenter(center: mouth.translate(0, 5), width: 7, height: 5),
        math.pi + 0.3,
        math.pi - 0.6,
        false,
        line,
      );
      if (mood == PetMood.lonely) _tear(canvas, Offset(eyeX, eyeY + 4));
      return;
    }
    if (_dog && mood == PetMood.happy) {
      _shape(
        canvas,
        Path()
          ..moveTo(-3.4, mouth.dy + 2)
          ..lineTo(-3, mouth.dy + 7)
          ..quadraticBezierTo(0, mouth.dy + 11, 3, mouth.dy + 7)
          ..lineTo(3.4, mouth.dy + 2)
          ..close(),
        AppColors.blush,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(-6, mouth.dy)
        ..quadraticBezierTo(-3, mouth.dy + 5, 0, mouth.dy + 0.6)
        ..quadraticBezierTo(3, mouth.dy + 5, 6, mouth.dy),
      line,
    );
  }

  void _eye(Canvas canvas, Offset at) => canvas
    ..drawOval(
      Rect.fromCenter(center: at, width: 6.4, height: 7.4),
      Paint()..color = AppColors.ink,
    )
    ..drawCircle(
      at.translate(-1.1, -1.6),
      1.35,
      Paint()..color = Colors.white,
    );

  void _tear(Canvas canvas, Offset at) {
    final fall = time == 0 ? 0.35 : (time / 1.9) % 1;
    canvas.drawOval(
      Rect.fromCenter(
        center: at.translate(1.5, 2 + 12 * fall),
        width: 4,
        height: 5.6,
      ),
      Paint()
        ..color = AppColors.sky.withValues(alpha: 1 - 0.7 * fall),
    );
  }

  void _crown(Canvas canvas, Offset at) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-0.06);
    _shape(
      canvas,
      Path()
        ..moveTo(-12, 2)
        ..lineTo(-14, -12)
        ..lineTo(-6.5, -6)
        ..lineTo(0, -16)
        ..lineTo(6.5, -6)
        ..lineTo(14, -12)
        ..lineTo(12, 2)
        ..quadraticBezierTo(0, -2, -12, 2)
        ..close(),
      AppColors.sun,
    );
    canvas
      ..drawPath(heartPath(const Offset(0, -5), 3.4), Paint()..color = AppColors.red)
      ..restore();
  }

  void _sparkles(Canvas canvas) {
    for (final (i, (x, y, r)) in const [
      (-42.0, -70.0, 6.0),
      (43.0, -84.0, 5.0),
      (45.0, -34.0, 4.0),
    ].indexed) {
      final size = time == 0 ? r : r * (0.65 + 0.35 * _wave(2.6, i * 2.1));
      canvas.drawPath(
        starPath(Offset(x, y), size),
        Paint()..color = AppColors.sun,
      );
    }
  }

  // Tree -------------------------------------------------------------------

  Color get _leaf => switch (mood) {
    PetMood.lonely => const Color(0xFFD8C56C),
    PetMood.hungry => const Color(0xFFA9CF7E),
    _ => const Color(0xFF7ECB8C),
  };

  void _tree(Canvas canvas) {
    if (stage <= 2) return _potted(canvas);
    final sway = _wave(1.4) * 0.018;
    final (double r, double crown) = switch (stage) {
      3 => (20, -46),
      4 => (27, -61),
      _ => (28, -64),
    };
    final trunk = stage == 3 ? 5.0 : 7.0;
    _shape(
      canvas,
      Path()
        ..moveTo(-trunk - 4, 0)
        ..quadraticBezierTo(-trunk + 1, -8, -trunk + 1, crown + r * 0.6)
        ..lineTo(trunk - 1, crown + r * 0.6)
        ..quadraticBezierTo(trunk - 1, -8, trunk + 4, 0)
        ..close(),
      const Color(0xFFB07A50),
    );
    canvas
      ..save()
      ..rotate(sway);
    final top = Offset(0, crown);
    var shape = Path()..addOval(Rect.fromCircle(center: top, radius: r));
    if (stage >= 4) {
      for (final (x, y, size) in const [
        (-0.86, 0.34, 0.72),
        (0.86, 0.34, 0.72),
        (-0.42, -0.5, 0.74),
        (0.46, -0.46, 0.74),
      ]) {
        shape = Path.combine(
          PathOperation.union,
          shape,
          Path()
            ..addOval(
              Rect.fromCircle(center: top + Offset(x, y) * r, radius: r * size),
            ),
        );
      }
    }
    _shape(canvas, shape, _leaf);
    canvas.drawArc(
      Rect.fromCircle(center: top, radius: r * 0.74),
      math.pi * 1.08,
      0.62,
      false,
      _ink
        ..color = Colors.white.withValues(alpha: 0.75)
        ..strokeWidth = 3.4,
    );
    if (stage == 4) {
      for (final (x, y) in const [(-0.95, 0.42), (0.96, 0.5), (0.5, -0.72)]) {
        _shape(canvas, _oval(r * x, crown + r * y, 9.5, 9.5), AppColors.red);
      }
    }
    if (stage == petStages) {
      for (final (i, (x, y, size)) in const [
        (-1.12, 0.32, 7.0),
        (1.14, 0.3, 7.0),
        (-0.62, -0.82, 6.5),
        (0.66, -0.78, 7.0),
        (0.02, -0.98, 6.0),
        (-0.86, -0.24, 5.0),
        (0.94, -0.3, 5.0),
      ].indexed) {
        _shape(
          canvas,
          heartPath(Offset(r * x, crown + r * y), size),
          i.isEven ? AppColors.blush : Colors.white,
        );
      }
    }
    _blossom(canvas, top, r);
    _leafFace(canvas, top.translate(0, r * 0.12));
    _starOn(canvas, top.translate(0, stage == 3 ? -r : -r * 1.24));
    if (pose.asleep) _snooze(canvas, top.translate(r, -r * 0.6));
    canvas.restore();
    if (mood == PetMood.lonely) {
      final fall = time == 0 ? 0.5 : (time / 3.2) % 1;
      canvas
        ..save()
        ..translate(r * 0.9 + 6 * math.sin(fall * 9), crown + 14 - crown * fall * 0.7)
        ..rotate(fall * 5);
      _shape(canvas, _oval(0, 0, 9, 5.5), _leaf);
      canvas.restore();
    }
  }

  void _potted(Canvas canvas) {
    if (stage == 2) {
      final sway = _wave(1.6) * 0.05 + (mood == PetMood.lonely ? 0.22 : 0);
      canvas
        ..save()
        ..translate(0, -28)
        ..rotate(sway);
      canvas.drawLine(
        const Offset(0, 2),
        const Offset(0, -18),
        _ink
          ..color = AppColors.leaf
          ..strokeWidth = 4.5,
      );
      for (final side in const [-1.0, 1.0]) {
        _shape(
          canvas,
          Path()
            ..moveTo(0, -15)
            ..quadraticBezierTo(side * 5, -32, side * 23, -30)
            ..quadraticBezierTo(side * 21, -13, 0, -15)
            ..close(),
          _leaf,
        );
      }
      canvas.restore();
    }
    // Earth, then the pot that wears the face.
    _shape(canvas, _oval(0, -28, 38, 11), const Color(0xFF8A5A3C));
    if (stage == 1) {
      _shape(canvas, _oval(0, -32, 11, 13), const Color(0xFFF3D9A4));
      canvas.drawPath(
        heartPath(const Offset(0, -31), 2.6),
        Paint()..color = AppColors.red,
      );
    }
    _shape(
      canvas,
      Path()
        ..moveTo(-20, -22)
        ..lineTo(20, -22)
        ..lineTo(15.5, -3)
        ..quadraticBezierTo(15, 0, 11, 0)
        ..lineTo(-11, 0)
        ..quadraticBezierTo(-15, 0, -15.5, -3)
        ..close(),
      AppColors.peach,
    );
    _shape(
      canvas,
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-23, -28, 46, 9),
            const Radius.circular(4),
          ),
        ),
      const Color(0xFFFFB78E),
    );
    _leafFace(canvas, const Offset(0, -12), small: true);
    final top = Offset(0, stage == 1 ? -41 : -52);
    if (pose.bloom > 0.05) {
      _shape(
        canvas,
        heartPath(top.translate(0, 2), 9 * pose.bloom),
        AppColors.blush,
      );
    }
    _starOn(canvas, top.translate(0, -2));
    if (pose.asleep) _snooze(canvas, const Offset(22, -34));
  }

  /// Hearts that open all over the crown.
  void _blossom(Canvas canvas, Offset top, double r) {
    if (pose.bloom <= 0.05) return;
    for (final (i, (x, y, size)) in const [
      (-0.74, -0.42, 6.5),
      (0.8, -0.34, 7.0),
      (0.06, -0.86, 7.5),
      (-0.98, 0.42, 6.0),
      (0.96, 0.46, 6.5),
      (-0.36, 0.74, 5.0),
      (0.42, 0.78, 5.5),
    ].indexed) {
      // One after another, not all at once.
      final open = ((pose.bloom - i * 0.07) / 0.58).clamp(0.0, 1.0);
      if (open <= 0) continue;
      final heart = heartPath(top + Offset(x, y) * r, size * open);
      final fill = i.isEven ? AppColors.blush : Colors.white;
      // A bud has no outline yet, or it would be a dark dot.
      open < 0.7
          ? canvas.drawPath(heart, Paint()..color = fill)
          : _shape(canvas, heart, fill);
    }
  }

  void _starOn(Canvas canvas, Offset at) {
    if (pose.star <= 0.05) return;
    _shape(canvas, starPath(at, 13 * pose.star), AppColors.sun);
  }

  /// Leaves and petals on their way down. They fall straight, however the tree
  /// moves.
  void _falling(Canvas canvas) {
    if (pose.drop <= 0 || pose.drop >= 1) return;
    final from = stage <= 2 ? -48.0 : -74.0;
    const places = [-3.0, 2.0, -1.0, 4.0, 0.4, -4.2, 3.2, 1.0, -2.2];
    for (var i = 0; i < 9; i++) {
      final life = ((pose.drop * 1.7) - i * 0.085).clamp(0.0, 1.0);
      if (life <= 0 || life >= 1) continue;
      final x = places[i] * 9.5 + 7 * math.sin(life * 8 + i * 2);
      canvas
        ..save()
        ..translate(x, from * (1 - life))
        ..rotate(life * 5 + i);
      final fill = i % 3 == 0
          ? Colors.white
          : i.isEven
          ? AppColors.blush
          : _leaf;
      final fade = life > 0.8 ? (1 - life) * 5 : 1.0;
      canvas.drawPath(
        i.isOdd ? _oval(0, 0, 9, 5.5) : heartPath(Offset.zero, 4.6),
        Paint()..color = fill.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  void _leafFace(Canvas canvas, Offset at, {bool small = false}) {
    final apart = small ? 7.0 : 8.5;
    final line = _ink..strokeWidth = 2.3;
    final blink = pose.shut || (time != 0 && (time + 1) % 3.9 < 0.13);
    canvas.save();
    canvas.translate(pose.look * (small ? 4 : 6), pose.nod * 0.5);
    for (final side in const [-1.0, 1.0]) {
      final eye = at.translate(side * apart, 0);
      if (blink) {
        canvas.drawArc(
          Rect.fromCenter(center: eye, width: 7, height: 5),
          0.2,
          math.pi - 0.4,
          false,
          line,
        );
      } else if (mood == PetMood.happy) {
        canvas.drawArc(
          Rect.fromCenter(center: eye.translate(0, 1), width: 7, height: 6.6),
          math.pi + 0.15,
          math.pi - 0.3,
          false,
          line,
        );
      } else {
        canvas
          ..save()
          ..translate(eye.dx, eye.dy)
          ..scale(0.82);
        _eye(canvas, Offset.zero);
        canvas.restore();
      }
      canvas.drawOval(
        Rect.fromCenter(
          center: at.translate(side * (apart + 5.5), 4),
          width: 5.6,
          height: 3.8,
        ),
        Paint()..color = const Color(0xCCFF8FB0),
      );
    }
    final sad = mood == PetMood.lonely || mood == PetMood.hungry;
    canvas.drawArc(
      Rect.fromCenter(
        center: at.translate(0, sad ? 7 : 3),
        width: 7,
        height: 5.5,
      ),
      sad ? math.pi + 0.3 : 0.2,
      math.pi - (sad ? 0.6 : 0.4),
      false,
      line,
    );
    if (mood == PetMood.lonely) _tear(canvas, at.translate(apart, 3));
    canvas.restore();
  }
}

/// The pet alone, standing at the bottom of whatever space it gets.
class PetPainter extends CustomPainter {
  const PetPainter({
    required this.kind,
    required this.stage,
    this.mood = PetMood.content,
    this.time = 0,
    this.pose = const PetPose(),
    this.shadow = true,
    this.fill = false,
  });

  final PetKind kind;
  final int stage;
  final PetMood mood;
  final double time;
  final PetPose pose;
  final bool shadow;

  /// Draws a small one as large as a grown one, for tiny pictures.
  final bool fill;

  static const _heights = [0.0, 54.0, 66.0, 74.0, 96.0, PetArt.tallest];

  @override
  void paint(Canvas canvas, Size size) {
    final tall = fill ? _heights[stage] : PetArt.tallest;
    final scale = math.min(
      size.height / (tall + 8),
      size.width / (fill && stage < 4 ? 72 : PetArt.width),
    );
    canvas
      ..save()
      ..translate(size.width / 2, size.height - 6 * scale)
      ..scale(scale);
    PetArt(kind: kind, stage: stage, mood: mood, time: time, pose: pose)
        .paint(canvas, shadow: shadow);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PetPainter old) =>
      old.kind != kind ||
      old.stage != stage ||
      old.mood != mood ||
      old.time != time ||
      old.pose != pose;
}
