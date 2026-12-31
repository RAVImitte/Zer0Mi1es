import 'dart:math' as math;
import 'dart:ui';

import 'pet.dart';

/// How the pet is standing at one instant. A dog, a cat and a tree read the
/// same pose in their own way.
class PetPose {
  const PetPose({
    this.x = 0,
    this.hop = 0,
    this.lean = 0,
    this.squash = 0,
    this.tilt = 0,
    this.look = 0,
    this.nod = 0,
    this.lie = 0,
    this.shy = 0,
    this.left = 0,
    this.right = 0,
    this.ears = 0,
    this.turns = 0,
    this.bloom = 0,
    this.star = 0,
    this.drop = 0,
    this.shut = false,
    this.awake = false,
    this.asleep = false,
    this.mood,
  });

  /// Sideways from its place between them.
  final double x;
  final double hop;

  /// Radians to the right, about its feet.
  final double lean;

  /// Share of height lost. Below 0 it stretches up.
  final double squash;

  /// Head only, to the right.
  final double tilt;

  /// Where the face points: -1 is you, 1 is your partner.
  final double look;

  /// How far the head hangs down.
  final double nod;

  /// 1 is flat on its belly.
  final double lie;

  /// Both paws over the eyes.
  final double shy;

  /// One paw up, on either side.
  final double left;
  final double right;

  /// 1 is ears down.
  final double ears;

  /// Whole turns on the spot.
  final double turns;

  /// Hearts opening in a tree.
  final double bloom;

  /// A star on top of a tree.
  final double star;

  /// How far falling leaves have come. 0 and 1 show none.
  final double drop;

  final bool shut;

  /// A newborn only opens its eyes when something happens.
  final bool awake;
  final bool asleep;

  /// Replaces how it feels for a moment.
  final PetMood? mood;

  static PetPose lerp(PetPose a, PetPose b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    final late = t > 0.5 ? b : a;
    return PetPose(
      x: l(a.x, b.x),
      hop: l(a.hop, b.hop),
      lean: l(a.lean, b.lean),
      squash: l(a.squash, b.squash),
      tilt: l(a.tilt, b.tilt),
      look: l(a.look, b.look),
      nod: l(a.nod, b.nod),
      lie: l(a.lie, b.lie),
      shy: l(a.shy, b.shy),
      left: l(a.left, b.left),
      right: l(a.right, b.right),
      ears: l(a.ears, b.ears),
      turns: b.turns,
      bloom: l(a.bloom, b.bloom),
      star: l(a.star, b.star),
      drop: b.drop,
      shut: late.shut,
      awake: late.awake,
      asleep: late.asleep,
      mood: late.mood,
    );
  }
}

double _ramp(double p, double from, double to) {
  final t = ((p - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _during(double p, double a, double b, double c, double d) =>
    _ramp(p, a, b) * (1 - _ramp(p, c, d));

/// Little jumps: [count] of them between [from] and [to].
double _jumps(double p, double from, double to, int count) {
  if (p <= from || p >= to) return 0;
  return math.sin((p - from) / (to - from) * math.pi * count).abs();
}

const _sad = PetMood.hungry;

/// What the pet does while the two of them do [type], at [p] from 0 to 1. The
/// moments match what they do: a peck, the hold, being forgiven.
///
/// [to] is 1 when it goes from you to your partner and -1 the other way.
PetPose petReacts(PetKind kind, String type, double p, {double to = 1}) =>
    switch (kind) {
      PetKind.dog => _dog(type, p, to),
      PetKind.cat => _cat(type, p, to),
      PetKind.tree => _tree(type, p, to),
    };

/// Loves everyone, and shows it.
PetPose _dog(String type, double p, double to) {
  switch (type) {
    case 'Kiss':
      // Paws over the eyes, one peek too early, then delighted.
      final shy = _during(p, 0.28, 0.38, 0.7, 0.78);
      final peek = _during(p, 0.5, 0.54, 0.6, 0.64);
      return PetPose(
        awake: true,
        shy: shy * (1 - 0.55 * peek),
        tilt: 0.12 * peek,
        nod: 2 * shy,
        hop: 11 * _jumps(p, 0.78, 0.97, 2),
        mood: PetMood.happy,
      );
    case 'Hug':
      // Wants to be in it: up on its hind legs with both paws on them.
      final up = _during(p, 0.22, 0.32, 0.8, 0.9);
      return PetPose(
        awake: true,
        hop: 12 * _jumps(p, 0.04, 0.22, 3) + 4 * _jumps(p, 0.34, 0.78, 5) * up,
        squash: -0.14 * up,
        left: up,
        right: up,
        shut: up > 0.6,
        mood: PetMood.happy,
      );
    case 'Sorry':
      // Flat on the floor until it is forgiven, then all is well.
      final low = _during(p, 0.12, 0.26, 0.56, 0.66);
      return PetPose(
        awake: true,
        lie: low,
        ears: low,
        nod: 3 * low,
        look: low * (p < 0.42 ? -to : to) * 0.9,
        hop: 14 * _jumps(p, 0.66, 0.94, 3),
        mood: low > 0.5 ? _sad : PetMood.happy,
      );
    case 'Promise':
      // Gives its paw on it.
      final give = _during(p, 0.2, 0.32, 0.78, 0.9);
      return PetPose(
        awake: true,
        right: give * (0.72 + 0.12 * math.sin(p * 46)),
        tilt: 0.14 * give,
        hop: 2.5 * math.max(0, math.sin(p * 46)) * give,
        mood: PetMood.happy,
      );
    case 'Note':
      // Watches it fly, and jumps to catch it on the way.
      final fly = _ramp(p, 0.1, 0.64);
      final leap = _ramp(p, 0.24, 0.62);
      return PetPose(
        awake: true,
        look: to * (2 * fly - 1),
        tilt: to * 0.12 * (2 * fly - 1),
        squash: 0.12 * _during(p, 0.14, 0.22, 0.24, 0.3),
        hop: 40 * math.sin(leap * math.pi),
        x: to * 14 * math.sin(leap * math.pi),
        left: math.sin(leap * math.pi) * 0.8,
        right: math.sin(leap * math.pi) * 0.8,
        mood: PetMood.happy,
      );
    case 'Match':
      // Chases its own tail.
      return PetPose(
        awake: true,
        turns: 4 * _ramp(p, 0.2, 0.74),
        hop: 16 * _jumps(p, 0.2, 0.92, 6),
        mood: PetMood.happy,
      );
    case 'Comfort':
      // Lies down with them and stays.
      final near = _during(p, 0.16, 0.32, 0.82, 0.94);
      return PetPose(
        awake: true,
        lie: near,
        ears: 0.7 * near,
        tilt: 0.16 * near,
        nod: 2 * near,
        look: near * math.sin(p * 9) * 0.7,
        mood: PetMood.content,
      );
    default:
      return const PetPose();
  }
}

/// Pretends not to care.
PetPose _cat(String type, double p, double to) {
  switch (type) {
    case 'Kiss':
      // Looks away, very politely. Then one glance.
      final away = _during(p, 0.26, 0.36, 0.86, 0.96);
      final glance = _during(p, 0.52, 0.57, 0.64, 0.69);
      return PetPose(
        awake: true,
        look: -away * (1 - 1.5 * glance),
        tilt: -0.14 * away * (1 - glance),
        nod: -1.5 * away,
        shut: away > 0.5 && glance < 0.4,
        mood: PetMood.content,
      );
    case 'Hug':
      // Winds around their legs, purring.
      final near = _during(p, 0.2, 0.3, 0.82, 0.92);
      final way = math.sin((p - 0.2) * 15);
      return PetPose(
        awake: true,
        x: 21 * way * near,
        lean: 0.15 * math.cos((p - 0.2) * 15) * near,
        look: math.cos((p - 0.2) * 15) * 0.8 * near,
        hop: 2 * math.sin(p * 60).abs() * near,
        shut: near > 0.6,
        mood: PetMood.happy,
      );
    case 'Sorry':
      // Ears flat, then a gentle push with the head.
      final low = _during(p, 0.14, 0.26, 0.54, 0.64);
      final rub = _during(p, 0.64, 0.72, 0.86, 0.94);
      return PetPose(
        awake: true,
        ears: low,
        nod: 4 * low,
        squash: 0.12 * low,
        look: low * -to * 0.8,
        x: to * 13 * rub,
        lean: to * 0.18 * rub,
        tilt: to * 0.2 * rub,
        shut: rub > 0.5,
        mood: low > 0.5 ? _sad : PetMood.happy,
      );
    case 'Promise':
      // Waves a paw, like the lucky ones in shop windows.
      final give = _during(p, 0.18, 0.3, 0.8, 0.9);
      return PetPose(
        awake: true,
        left: give * (0.8 + 0.2 * math.sin(p * 34)),
        tilt: -0.08 * give,
        shut: give > 0.6,
        mood: PetMood.happy,
      );
    case 'Note':
      // Crouches, wiggles, and bats at it.
      final fly = _ramp(p, 0.1, 0.64);
      final crouch = _during(p, 0.08, 0.16, 0.28, 0.34);
      final swat = math.sin(_ramp(p, 0.3, 0.56) * math.pi);
      return PetPose(
        awake: true,
        lie: 0.55 * crouch,
        x: 2.4 * math.sin(p * 90) * crouch + to * 8 * swat,
        look: to * (2 * fly - 1),
        squash: -0.12 * swat,
        hop: 20 * swat,
        left: to < 0 ? swat : 0,
        right: to > 0 ? swat : 0,
        mood: PetMood.content,
      );
    case 'Match':
      // One enormous leap, and two for good measure.
      final big = _ramp(p, 0.24, 0.5);
      return PetPose(
        awake: true,
        squash: 0.16 * _during(p, 0.16, 0.22, 0.24, 0.28) -
            0.12 * math.sin(big * math.pi),
        turns: big,
        hop: 46 * math.sin(big * math.pi) + 15 * _jumps(p, 0.52, 0.92, 4),
        left: math.sin(big * math.pi),
        right: math.sin(big * math.pi),
        mood: PetMood.happy,
      );
    case 'Comfort':
      // Curls up at their feet and purrs.
      final near = _during(p, 0.16, 0.32, 0.84, 0.95);
      return PetPose(
        awake: true,
        lie: near,
        tilt: 0.22 * near,
        nod: 3 * near,
        x: 0.7 * math.sin(p * 190) * near,
        shut: near > 0.5,
        mood: PetMood.content,
      );
    default:
      return const PetPose();
  }
}

/// Cannot walk, so it speaks in blossom, leaves and wind.
PetPose _tree(String type, double p, double to) {
  switch (type) {
    case 'Kiss':
      // Blushes into bloom with the kiss.
      final open = _during(p, 0.34, 0.5, 0.9, 1);
      return PetPose(
        awake: true,
        bloom: open,
        squash: -0.07 * math.sin(_ramp(p, 0.34, 0.6) * math.pi),
        shut: p > 0.38 && p < 0.7,
        mood: PetMood.happy,
      );
    case 'Hug':
      // Sways with them and rains petals.
      final near = _during(p, 0.2, 0.3, 0.8, 0.92);
      return PetPose(
        awake: true,
        lean: 0.12 * math.sin((p - 0.3) * 20) * near,
        bloom: near,
        drop: _between(p, 0.26, 0.96),
        shut: near > 0.6,
        mood: PetMood.happy,
      );
    case 'Sorry':
      // Hangs its branches, then lifts them again.
      final low = _during(p, 0.14, 0.28, 0.54, 0.66);
      return PetPose(
        awake: true,
        lean: -to * 0.16 * low,
        squash: 0.13 * low - 0.06 * math.sin(_ramp(p, 0.6, 0.8) * math.pi),
        bloom: _during(p, 0.62, 0.74, 0.92, 1),
        mood: low > 0.5 ? _sad : PetMood.happy,
      );
    case 'Promise':
      // Wears it like a star.
      return PetPose(
        awake: true,
        star: _during(p, 0.28, 0.4, 0.84, 0.94),
        squash: -0.05 * math.sin(_ramp(p, 0.26, 0.5) * math.pi),
        mood: PetMood.happy,
      );
    case 'Note':
      // Bends in the wind as it flies past.
      final gust = math.sin(_ramp(p, 0.16, 0.74) * math.pi);
      return PetPose(
        awake: true,
        lean: to * 0.2 * gust,
        look: to * (2 * _ramp(p, 0.1, 0.64) - 1),
        drop: _between(p, 0.26, 0.92),
        mood: PetMood.happy,
      );
    case 'Match':
      // Shakes everything it has.
      final party = _during(p, 0.18, 0.28, 0.78, 0.9);
      return PetPose(
        awake: true,
        lean: 0.09 * math.sin(p * 62) * party,
        hop: 5 * _jumps(p, 0.2, 0.86, 7),
        bloom: party,
        drop: _between(p, 0.22, 0.95),
        mood: PetMood.happy,
      );
    case 'Comfort':
      // Leans over them like a roof.
      final near = _during(p, 0.16, 0.34, 0.82, 0.95);
      return PetPose(
        awake: true,
        lean: 0.07 * math.sin(p * 11) * near,
        bloom: 0.6 * near,
        drop: _between(p, 0.3, 0.98),
        shut: near > 0.5,
        mood: PetMood.content,
      );
    default:
      return const PetPose();
  }
}

double _between(double p, double from, double to) =>
    ((p - from) / (to - from)).clamp(0.0, 1.0);

/// While they hold hands, [together] from 0 to 1. Before that it looks at
/// whoever is reaching: [reaching] is -1 for you and 1 for your partner.
PetPose petHoldsOn(
  PetKind kind,
  double time, {
  required double together,
  required double reaching,
}) {
  final waiting = PetPose(
    awake: true,
    look: reaching,
    tilt: 0.12 * reaching,
    mood: PetMood.content,
  );
  final joined = switch (kind) {
    // From one face to the other, unable to choose.
    PetKind.dog => PetPose(
        awake: true,
        look: math.sin(time * 2.2),
        tilt: 0.1 * math.sin(time * 2.2),
        hop: 7 * math.sin(time * 5).abs(),
        mood: PetMood.happy,
      ),
    // A long, slow rub against both.
    PetKind.cat => PetPose(
        awake: true,
        x: 11 * math.sin(time * 1.5),
        lean: 0.13 * math.sin(time * 1.5),
        tilt: 0.12 * math.sin(time * 1.5),
        shut: true,
        mood: PetMood.happy,
      ),
    PetKind.tree => PetPose(
        awake: true,
        lean: 0.05 * math.sin(time * 1.4),
        bloom: 1,
        mood: PetMood.happy,
      ),
  };
  return PetPose.lerp(waiting, joined, together);
}

/// Curled up, because both of them are asleep.
const petSleeps = PetPose(lie: 1, nod: 3, tilt: 0.14, shut: true, asleep: true);
