import 'dart:math' as math;
import 'dart:ui';

import 'figure.dart';

/// How a person is standing at one instant. "Inner" is the side facing their
/// partner.
class FigurePose {
  const FigurePose({
    this.lean = 0,
    this.hop = 0,
    this.squash = 0,
    this.shake = 0,
    this.tilt = 0,
    this.reach = 0,
    this.wrap = 0,
    this.armsUp = 0,
    this.offer = 0,
    this.blush = 0,
    this.eyesShut = false,
    this.kissing = false,
    this.face,
  });

  /// Radians towards the partner.
  final double lean;
  final double hop;

  /// Share of height lost to a squish.
  final double squash;
  final double shake;

  /// Head only, towards the partner.
  final double tilt;

  /// Inner arm out to the partner, 0 to 1.
  final double reach;

  /// Inner arm around the partner, 0 to 1.
  final double wrap;
  final double armsUp;

  /// Holding a flower out, 0 to 1.
  final double offer;
  final double blush;
  final bool eyesShut;
  final bool kissing;

  /// Replaces the mood's face for a moment.
  final FaceMood? face;

  static FigurePose lerp(FigurePose a, FigurePose b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    final late = t > 0.5 ? b : a;
    return FigurePose(
      lean: l(a.lean, b.lean),
      hop: l(a.hop, b.hop),
      squash: l(a.squash, b.squash),
      shake: l(a.shake, b.shake),
      tilt: l(a.tilt, b.tilt),
      reach: l(a.reach, b.reach),
      wrap: l(a.wrap, b.wrap),
      armsUp: l(a.armsUp, b.armsUp),
      offer: l(a.offer, b.offer),
      blush: l(a.blush, b.blush),
      eyesShut: late.eyesShut,
      kissing: late.kissing,
      face: late.face,
    );
  }
}

/// Each mood moves in its own way. At [time] 0 everyone stands still.
FigurePose moodPose(FaceMood mood, double time) {
  double wave(double seconds, [double shift = 0]) =>
      math.sin((time / seconds + shift) * 2 * math.pi);
  final breath = 0.012 * wave(3.4);
  return switch (mood) {
    FaceMood.calm => FigurePose(squash: breath, lean: 0.012 * wave(5)),
    FaceMood.happy => FigurePose(
        lean: 0.05 * wave(1.8),
        hop: 3.5 * wave(0.9).abs(),
        squash: breath,
        blush: 0.4,
      ),
    FaceMood.excited => FigurePose(
        hop: time == 0 ? 0 : 17 * wave(1.1).abs(),
        squash: time == 0 ? 0 : 0.05 * (1 - wave(1.1).abs() * 2),
        armsUp: 0.72 + 0.28 * wave(0.55),
        blush: 0.7,
      ),
    FaceMood.tired => FigurePose(
        lean: 0.035 * wave(4.6),
        squash: 0.03 + 0.02 * wave(4.6),
        tilt: 0.07 + 0.06 * math.max(0, wave(4.6)),
      ),
    FaceMood.sad => FigurePose(
        squash: 0.03 + 0.015 * wave(3.6),
        tilt: -0.08 + 0.025 * wave(3.6),
      ),
    FaceMood.angry => FigurePose(
        shake: 1.4 * wave(0.13) * (wave(2.6) > 0 ? 1 : 0.15),
        squash: 0.02 * wave(1.3),
        blush: 1,
      ),
    FaceMood.devastated => FigurePose(
        squash: 0.05 + 0.02 * wave(0.42),
        tilt: -0.12,
        shake: 0.7 * wave(0.21),
      ),
    FaceMood.asleep => FigurePose(
        squash: 0.03 + 0.025 * wave(4.2),
        tilt: 0.15 + 0.02 * wave(4.2),
      ),
  };
}
