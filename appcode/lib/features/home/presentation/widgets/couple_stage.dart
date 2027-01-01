import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/utils/partner_scene.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/domain/figure_pose.dart';
import '../../../figure/presentation/figure_painter.dart';
import '../../../pet/pet.dart';
import '../../../pet/pet_painter.dart';
import '../../../pet/pet_pose.dart';
import '../../../together/touch_provider.dart';

/// What the painter needs to know about one person.
@immutable
class StagePerson {
  const StagePerson({
    required this.figure,
    required this.clothes,
    required this.mood,
    required this.scene,
  });

  final Figure figure;
  final Clothes clothes;
  final FaceMood mood;
  final PartnerScene scene;

  /// Room from the soles to the top of the hair or hat, at the highest hop.
  double get reach {
    final hat = switch (figure.headwear) {
      Headwear.party => 298.0,
      Headwear.beanie => 288.0,
      Headwear.catEars => 282.0,
      Headwear.turban => 285.0,
      Headwear.tiara => 280.0,
      Headwear.bucket || Headwear.sunHat => 276.0,
      _ => 272.0,
    };
    final hair = switch (figure.hair) {
      HairStyle.quiff || HairStyle.spiky => 281.0,
      HairStyle.bun => 281.0,
      _ => 272.0,
    };
    return math.max(hat, hair) + (mood == FaceMood.excited ? 18 : 0);
  }
}

/// The pet sits a little nearer to us than their shoes.
const kPetInFront = 9.0;

/// Small ones are drawn a little larger, so a newborn is still easy to see and
/// a grown one never hides the hands they hold.
double petScale(int stage, double person) =>
    person * const [1.0, 1.25, 1.15, 1.1, 1.0, 0.98][stage];

/// Where everyone stands in a scene of one size, so words and lines can point
/// at the people the painter draws.
@immutable
class StagePlace {
  StagePlace(
    this.size, {
    required double top,
    required double bottom,
    required StagePerson me,
    StagePerson? partner,
  }) : feet = size.height - bottom,
       // Both are drawn to one scale, so the taller one decides.
       scale = math.max(
         0.2,
         math.min(
           (size.height - bottom - top) / math.max(me.reach, partner?.reach ?? 0),
           size.width * 0.5 / 202,
         ),
       );

  final Size size;
  final double feet;
  final double scale;

  /// Under their name where there is room. What they hold is on the outside,
  /// so in a narrow scene each stands a little further in.
  double get outside => math.max(0.25, 115 * scale / size.width);

  Offset get mine => Offset(size.width * outside, feet);
  Offset get theirs => Offset(size.width * (1 - outside), feet);

  /// A spot on your partner, in the units they are drawn in.
  Offset onTheirs(double x, double y) =>
      theirs + (Offset(x, y) - FigureArt.feet) * scale;

  Offset get myHead => mine + Offset(0, (44 - FigureArt.feet.dy) * scale);
}

const _lengths = {
  'Kiss': 3.0,
  'Hug': 3.8,
  'Sorry': 3.8,
  'Promise': 3.4,
  'Note': 2.4,
  'Match': 3.6,
  'Comfort': 3.6,
};

/// The two of them on one hill, each under their own sky. You left,
/// your partner right, as in "you and Mira". Moods keep moving; a kiss or hug plays out between them.
class CoupleStage extends StatefulWidget {
  const CoupleStage({
    super.key,
    required this.partner,
    required this.me,
    required this.top,
    required this.bottom,
    this.touch = const TouchState(),
    this.pet,
    this.aside = 0,
    this.pull = 0,
  });

  /// How far you and the pet have stepped out of the picture, to look at your
  /// partner alone.
  final double aside;

  /// How far you have pulled the moon down over your side, or the sun when you
  /// are asleep.
  final double pull;

  /// What they raise together, sitting in front of them.
  final Pet? pet;

  /// Null while unpaired: an outline stands in.
  final StagePerson? partner;
  final StagePerson me;
  final TouchState touch;

  /// Space kept clear above the heads and below the feet.
  final double top;
  final double bottom;

  @override
  State<CoupleStage> createState() => CoupleStageState();
}

class CoupleStageState extends State<CoupleStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _frame = _Frame();
  double _now = 0;
  double _painted = 0;
  double _gestureStart = 0;

  /// When something last went into the pet's bowl.
  double? _fedAt;
  Timer? _still;
  Completer<void>? _done;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_moves) _showTouch();
    _settle();
  }

  @override
  void didUpdateWidget(CoupleStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_moves) _showTouch();
    final before = oldWidget.pet, now = widget.pet;
    if (before != null && now != null && now.bowl > before.bowl) {
      _fedAt = _now;
    }
  }

  @override
  void dispose() {
    _still?.cancel();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// Without movement, hands are either held out or not.
  void _showTouch() => _frame
    ..mine = widget.touch.mine ? 1 : 0
    ..theirs = widget.touch.theirs ? 1 : 0
    ..changed();

  bool get _moves => AppMotion.idle && !AppMotion.reduced(context);

  void _settle() {
    final run = _moves || (_frame.type != null && !AppMotion.reduced(context));
    if (run && !_ticker.isActive) {
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
      _now = 0;
    }
  }

  void _onTick(Duration elapsed) {
    final before = _now;
    _now = elapsed.inMicroseconds / 1e6;
    if (_frame.type != null) {
      final p = (_now - _gestureStart) / _lengths[_frame.type]!;
      if (p >= 1) return stop();
      _frame.progress = p;
    } else if (_now - _painted < 1 / 32) {
      // Breathing does not need every frame, and phones need their battery.
      return;
    }
    final step = 1 - math.exp(-(_now - math.min(before, _painted)) * 9);
    _painted = _now;
    double near(double from, bool on) =>
        from + ((on ? 1.0 : 0.0) - from) * step.clamp(0, 1);
    _frame
      ..time = _moves ? _now + 0.01 : 0
      ..fed = _fedAt == null ? 1 : math.min(1, (_now - _fedAt!) / 1.6)
      ..mine = near(_frame.mine, widget.touch.mine)
      ..theirs = near(_frame.theirs, widget.touch.theirs)
      ..changed();
  }

  /// Plays a gesture from start to finish. Completes when it is over.
  Future<void> play(String type, {required bool fromMe}) {
    if (!_lengths.containsKey(type)) return Future.value();
    _still?.cancel();
    _done?.complete();
    _done = Completer<void>();
    _frame
      ..type = type
      ..fromMe = fromMe
      ..progress = 0;
    if (AppMotion.reduced(context)) {
      // One still picture instead of movement.
      _frame
        ..progress = 0.55
        ..changed();
      _still = Timer(const Duration(milliseconds: 1800), stop);
    } else {
      if (!_ticker.isActive) {
        _now = _painted = 0;
        _ticker.start();
      }
      _gestureStart = _now;
    }
    return _done!.future;
  }

  void stop() {
    _still?.cancel();
    _frame
      ..type = null
      ..changed();
    _done?.complete();
    _done = null;
    if (mounted) _settle();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: _StagePainter(
            frame: _frame,
            partner: widget.partner,
            me: widget.me,
            pet: widget.pet,
            top: widget.top,
            bottom: widget.bottom,
            aside: widget.aside,
            pull: widget.pull,
          ),
          child: const SizedBox.expand(),
        ),
      );
}

class _Frame extends ChangeNotifier {
  double time = 0;
  String? type;
  bool fromMe = true;
  double progress = 0;

  /// How far each hand is held out.
  double mine = 0;
  double theirs = 0;

  /// How far the pet is through its happy jump. 1 when it isn't jumping.
  double fed = 1;

  void changed() => notifyListeners();
}

double _ramp(double p, double from, double to) {
  final t = ((p - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// In, held, and out again.
double _there(double p, double arrive, double leave) =>
    _ramp(p, 0, arrive) * (1 - _ramp(p, leave, 1));

class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.frame,
    required this.partner,
    required this.me,
    required this.top,
    required this.bottom,
    required this.aside,
    required this.pull,
    this.pet,
  }) : super(repaint: frame);

  final _Frame frame;
  final StagePerson? partner;
  final StagePerson me;
  final Pet? pet;
  final double top;
  final double bottom;
  final double aside;
  final double pull;

  @override
  void paint(Canvas canvas, Size size) {
    final place = StagePlace(
      size,
      top: top,
      bottom: bottom,
      me: me,
      partner: partner,
    );
    final feet = place.feet, scale = place.scale;
    _sky(canvas, size, feet);
    if (pull > 0) _bedtime(canvas, size);

    final apart = place.theirs.dx - place.mine.dx;
    var mine = moodPose(me.mood, frame.time);
    final other = partner;
    var theirs = other == null
        ? const FigurePose()
        : moodPose(other.mood, frame.time + 1.3);
    var myShift = 0.0, theirShift = 0.0;
    double closing(double units) => math.max(0, apart - units * scale);

    // Holding hands, live.
    if (frame.mine > 0.01) {
      mine = FigurePose.lerp(
          mine, const FigurePose(reach: 1, lean: 0.05, blush: 0.8), frame.mine);
    }
    if (frame.theirs > 0.01) {
      theirs = FigurePose.lerp(theirs,
          const FigurePose(reach: 1, lean: 0.05, blush: 0.8), frame.theirs);
    }
    if (pull > 0) {
      mine = FigurePose.lerp(
        mine,
        me.mood == FaceMood.asleep
            // A good stretch in the morning, and nodding off at night.
            ? const FigurePose(armsUp: 1, squash: -0.03, blush: 0.6)
            : const FigurePose(squash: 0.05, tilt: 0.22, eyesShut: true),
        pull,
      );
    }
    final away = aside * size.width * 0.62;
    final walk = aside > 0 && aside < 1
        ? 6 * math.sin(aside * math.pi * 4).abs()
        : 0.0;
    if (walk > 0) {
      mine = FigurePose.lerp(
        mine,
        FigurePose(hop: walk, face: FaceMood.happy),
        0.9,
      );
    }
    final together = math.min(frame.mine, frame.theirs);
    myShift = theirShift = closing(176) / 2 * together;

    final type = other == null ? null : frame.type;
    final p = frame.progress;
    if (type != null) {
      final act = _act(type, p);
      // Ease out of the mood and back into it, so nobody jumps.
      final weight = _ramp(p, 0, 0.08) * (1 - _ramp(p, 0.93, 1));
      FigurePose blend(FigurePose idle, FigurePose to) =>
          FigurePose.lerp(idle, to, weight);
      final giver = frame.fromMe ? mine : theirs;
      final taker = frame.fromMe ? theirs : mine;
      final gap = closing(act.sep) * act.near;
      if (frame.fromMe) {
        mine = blend(giver, act.giver);
        theirs = blend(taker, act.taker);
        myShift = gap * act.share;
        theirShift = gap * (1 - act.share);
      } else {
        theirs = blend(giver, act.giver);
        mine = blend(taker, act.taker);
        theirShift = gap * act.share;
        myShift = gap * (1 - act.share);
      }
    }

    final left = place.mine + Offset(myShift - away, 0);
    final right = place.theirs - Offset(theirShift, 0);
    final hugging = type == 'Hug' && _there(p, 0.2, 0.84) > 0.5;

    void person(StagePerson who, FigurePose pose, Offset at,
        {bool armOnly = false}) {
      // Everyone is drawn facing left, so whoever stands left is turned.
      final mirrored = at == left;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(mirrored ? -scale : scale, scale);
      canvas.translate(-FigureArt.feet.dx, -FigureArt.feet.dy);
      final art = FigureArt(
        figure: who.figure,
        clothes: who.clothes,
        mood: who.mood,
        pose: pose,
        time: frame.time == 0 ? 0 : frame.time + (mirrored ? 0 : 1.3),
      );
      armOnly
          ? art.paintInnerArm(canvas)
          : art.paint(canvas, innerArm: !hugging);
      canvas.restore();
    }

    if (other == null) {
      _missing(canvas, right, scale);
    } else {
      person(other, theirs, right);
    }
    person(me, mine, left);
    if (hugging && other != null) {
      person(other, theirs, right, armOnly: true);
      person(me, mine, left, armOnly: true);
    }

    _pet(
      canvas,
      Offset(size.width / 2 - away * 1.1, feet + kPetInFront),
      scale,
      walk,
    );

    final middle = Offset((left.dx + right.dx) / 2, feet);
    if (type != null) _effects(canvas, type, p, middle, left, right, scale);
    if (together > 0.5) {
      for (var i = 0; i < 3; i++) {
        final life = (frame.time / 1.8 + i / 3) % 1;
        _heart(
          canvas,
          middle +
              Offset(math.sin(life * 5 + i * 2) * 12, -112 - 64 * life) * scale,
          9 * scale,
          math.sin(math.max(0.12, life) * math.pi),
          i,
        );
      }
    }
  }

  /// What the pet is doing right now, by what the two of them are doing.
  PetPose _petPose(Pet one) {
    final idle = me.mood == FaceMood.asleep && partner?.mood == FaceMood.asleep
        ? petSleeps
        : const PetPose();
    final type = partner == null ? null : frame.type;
    if (type != null) {
      final p = frame.progress;
      return PetPose.lerp(
        idle,
        petReacts(one.kind, type, p, to: frame.fromMe ? 1 : -1),
        _ramp(p, 0, 0.08) * (1 - _ramp(p, 0.94, 1)),
      );
    }
    final held = math.max(frame.mine, frame.theirs);
    if (held < 0.01) return idle;
    return PetPose.lerp(
      idle,
      petHoldsOn(
        one.kind,
        frame.time,
        together: math.min(frame.mine, frame.theirs),
        reaching: frame.theirs - frame.mine,
      ),
      held,
    );
  }

  void _pet(Canvas canvas, Offset at, double scale, double walk) {
    final one = pet;
    if (one == null) return;
    final p = frame.fed;
    final jumping = p < 1;
    final still = _petPose(one);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(petScale(one.stage, scale));
    PetArt(
      kind: one.kind,
      stage: one.stage,
      mood: one.mood,
      time: frame.time == 0 ? 0 : frame.time + 0.6,
      pose: walk > 0
          ? PetPose(hop: walk, awake: true, look: -1)
          : jumping && frame.type == null
          ? PetPose(
              hop: 14 * math.sin(p * math.pi * 3).abs() * (1 - p),
              awake: true,
              mood: PetMood.happy,
            )
          : still,
    ).paint(canvas);
    canvas.restore();
    if (jumping) {
      _heart(
        canvas,
        at + Offset(0, -(PetArt.tallest * 0.7 + 46 * p)) * scale,
        12 * scale,
        math.sin(p * math.pi),
        0,
      );
    }
  }

  // Gestures --------------------------------------------------------------

  _Act _act(String type, double p) {
    final step = 5 * math.sin(p * 60).abs();
    double walking(double arrive, double leave) =>
        p < arrive || p > leave ? step : 0;
    switch (type) {
      case 'Kiss':
        final near = _there(p, 0.24, 0.8);
        final peck = _ramp(p, 0.28, 0.4) * (1 - _ramp(p, 0.62, 0.76));
        return _Act(
          near: near,
          sep: 98,
          giver: FigurePose(
            hop: walking(0.24, 0.8),
            lean: 0.13 * peck,
            tilt: 0.1 * peck,
            blush: 1,
            kissing: peck > 0.4,
            face: FaceMood.happy,
          ),
          taker: FigurePose(
            hop: walking(0.24, 0.8) + 7 * math.sin(_ramp(p, 0.42, 0.6) * math.pi),
            lean: 0.05 * peck,
            tilt: -0.05 * peck,
            blush: 1,
            eyesShut: peck > 0.4,
            face: FaceMood.happy,
          ),
        );
      case 'Hug':
        final near = _there(p, 0.2, 0.84);
        final hold = _ramp(p, 0.16, 0.3) * (1 - _ramp(p, 0.78, 0.9));
        final sway = 0.05 * math.sin((p - 0.3) * 20) * hold;
        FigurePose arms(double side) => FigurePose(
              hop: walking(0.2, 0.84),
              reach: _ramp(p, 0.02, 0.14) * (1 - hold),
              wrap: hold,
              lean: 0.05 * hold + sway * side,
              tilt: 0.14 * hold,
              squash: 0.02 * hold,
              blush: 1,
              eyesShut: hold > 0.4,
              face: FaceMood.happy,
            );
        return _Act(near: near, sep: 74, giver: arms(1), taker: arms(-1));
      case 'Sorry':
        final near = _there(p, 0.24, 0.86);
        final bow = _ramp(p, 0.2, 0.36) * (1 - _ramp(p, 0.6, 0.72));
        final forgiven = _ramp(p, 0.56, 0.68);
        return _Act(
          near: near,
          sep: 128,
          share: 1,
          giver: FigurePose(
            hop: p > 0.86 ? step : 0,
            lean: 0.1 * bow,
            tilt: 0.24 * bow,
            squash: 0.04 * bow,
            offer: _ramp(p, 0.22, 0.36) * (1 - _ramp(p, 0.8, 0.88)),
            blush: 0.5 + 0.5 * forgiven,
            face: forgiven > 0.5 ? FaceMood.happy : FaceMood.sad,
          ),
          taker: FigurePose(
            hop: 8 * math.sin(_ramp(p, 0.56, 0.72) * math.pi),
            tilt: 0.08 * forgiven,
            blush: forgiven,
            eyesShut: p > 0.6 && p < 0.82,
            face: forgiven > 0.3 ? FaceMood.happy : FaceMood.calm,
          ),
        );
      case 'Promise':
        final hold = _ramp(p, 0.1, 0.26) * (1 - _ramp(p, 0.78, 0.92));
        final shake = 3 * math.sin(p * 46) * hold;
        final pose = FigurePose(
          reach: hold,
          lean: 0.05 * hold,
          hop: math.max(0, shake),
          blush: 0.9,
          face: FaceMood.happy,
        );
        return _Act(
            near: _there(p, 0.22, 0.84), sep: 176, giver: pose, taker: pose);
      case 'Match':
        // In, three jumps together with arms up, and back.
        final party = _ramp(p, 0.18, 0.28) * (1 - _ramp(p, 0.78, 0.88));
        FigurePose cheer(double late) => FigurePose(
              hop: walking(0.18, 0.86) +
                  26 * (math.sin((p - 0.2 - late) * 5 * math.pi)).abs() * party,
              armsUp: party,
              squash: 0.03 * party * math.cos((p - 0.2 - late) * 10 * math.pi),
              blush: 0.9,
              face: FaceMood.excited,
            );
        return _Act(
            near: _there(p, 0.2, 0.86),
            sep: 150,
            giver: cheer(0),
            taker: cheer(0.02));
      case 'Comfort':
        final close = _ramp(p, 0.2, 0.34) * (1 - _ramp(p, 0.8, 0.9));
        final sway = 0.03 * math.sin(p * 16) * close;
        FigurePose lean(double side) => FigurePose(
              hop: walking(0.22, 0.86),
              lean: 0.07 * close + sway * side,
              tilt: 0.2 * close,
              reach: 0.6 * _ramp(p, 0.04, 0.2) * (1 - _ramp(p, 0.8, 0.9)),
              blush: close,
              eyesShut: close > 0.6,
            );
        return _Act(
            near: _there(p, 0.22, 0.86), sep: 104, giver: lean(1), taker: lean(-1));
      default:
        final caught = math.sin(_ramp(p, 0.62, 0.9) * math.pi);
        return _Act(
          near: 0,
          sep: 200,
          giver: FigurePose(
            reach: math.sin(_ramp(p, 0, 0.4) * math.pi),
            blush: 0.8,
            face: FaceMood.happy,
          ),
          taker: FigurePose(
            hop: 14 * caught,
            armsUp: caught,
            blush: caught,
            face: FaceMood.happy,
          ),
        );
    }
  }

  void _effects(Canvas canvas, String type, double p, Offset middle,
      Offset left, Offset right, double scale) {
    Offset up(double x, double y) => middle + Offset(x, -y) * scale;
    final toRight = frame.fromMe ? 1.0 : -1.0;
    switch (type) {
      case 'Kiss':
        final big = _ramp(p, 0.4, 0.52) * (1 - _ramp(p, 0.72, 0.86));
        if (big > 0) {
          _heart(canvas, up(0, 236 + 14 * p), 25 * scale * big, 1, 0,
              outlined: true);
        }
        for (var i = 0; i < 9; i++) {
          final life = _ramp(p, 0.42 + i * 0.018, 0.86 + i * 0.012);
          if (life <= 0 || life >= 1) continue;
          final angle = -math.pi * (0.08 + 0.84 * i / 8);
          _heart(
            canvas,
            up(0, 192) + Offset.fromDirection(angle, (24 + 84 * life) * scale),
            (6 + 3.0 * (i % 3)) * scale,
            math.sin(life * math.pi),
            i,
          );
        }
      case 'Hug':
        for (var i = 0; i < 8; i++) {
          final life = ((p - 0.26) * 2.1 - i * 0.11).clamp(0.0, 1.0);
          if (life <= 0 || life >= 1) continue;
          _heart(
            canvas,
            up((i.isEven ? 1 : -1) * (22.0 + i * 9) + 9 * math.sin(life * 7),
                150 + 130 * life),
            (7 + 2.5 * (i % 3)) * scale,
            math.sin(life * math.pi),
            i,
          );
        }
      case 'Sorry':
        final pop = _ramp(p, 0.58, 0.68) * (1 - _ramp(p, 0.84, 0.94));
        if (pop > 0) {
          final taker = frame.fromMe ? right : left;
          _heart(canvas, taker + Offset(toRight * -14, -268) * scale,
              17 * scale * pop, 1, 0, outlined: true);
        }
      case 'Promise':
        final glow = _ramp(p, 0.26, 0.4) * (1 - _ramp(p, 0.76, 0.88));
        if (glow > 0) {
          final at = up(0, 112);
          for (var i = 0; i < 8; i++) {
            final ray = Offset.fromDirection(i * math.pi / 4 + p * 2);
            canvas.drawLine(
              at + ray * 21 * scale,
              at + ray * (27 + 9 * glow) * scale,
              Paint()
                ..color = AppColors.sun
                ..strokeCap = StrokeCap.round
                ..strokeWidth = 5 * scale * glow,
            );
          }
          _heart(canvas, up(0, 118), 14 * scale * glow, 1, 0, outlined: true);
        }
      case 'Match':
        final random = math.Random(4);
        const paper = [
          AppColors.red,
          AppColors.sun,
          AppColors.sky,
          AppColors.mint,
          AppColors.blush,
          Colors.white,
        ];
        for (var i = 0; i < 46; i++) {
          final begin = 0.2 + random.nextDouble() * 0.22;
          final side = random.nextDouble() * 2 - 1;
          final rise = 150 + random.nextDouble() * 190;
          final turn = random.nextDouble() * 6;
          final life = ((p - begin) / 0.55).clamp(0.0, 1.0);
          if (life <= 0 || life >= 1) continue;
          final at = up(
            side * 190 * math.sqrt(life) + 6 * math.sin(life * 14 + turn),
            170 + rise * 4 * life * (1 - life) - 150 * life * life,
          );
          canvas
            ..save()
            ..translate(at.dx, at.dy)
            ..rotate(turn + life * 9);
          final ink = Paint()
            ..color = paper[i % paper.length]
                .withValues(alpha: (1 - life) < 0.2 ? (1 - life) * 5 : 1);
          if (i % 3 == 0) {
            canvas.drawPath(heartPath(Offset.zero, 9 * scale), ink);
          } else {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: Offset.zero,
                  width: 13 * scale,
                  height: 8 * scale * (0.3 + 0.7 * math.cos(life * 20).abs()),
                ),
                Radius.circular(2 * scale),
              ),
              ink,
            );
          }
          canvas.restore();
        }
      case 'Comfort':
        for (var i = 0; i < 5; i++) {
          final life = ((p - 0.3) * 1.9 - i * 0.14).clamp(0.0, 1.0);
          if (life <= 0 || life >= 1) continue;
          _heart(
            canvas,
            up(12 * math.sin(life * 6 + i * 2), 232 + 74 * life),
            (7 + 2.0 * (i % 3)) * scale,
            math.sin(life * math.pi),
            i,
          );
        }
      case 'Note':
        final fly = _ramp(p, 0.1, 0.64);
        final from = frame.fromMe ? left : right;
        final to = frame.fromMe ? right : left;
        if (p < 0.7) {
          final at = Offset.lerp(from, to, fly)! +
              Offset(0, -140 - 120 * math.sin(fly * math.pi)) * scale;
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(toRight * 0.25 * math.cos(fly * math.pi));
          canvas.scale(scale * _ramp(p, 0.02, 0.14));
          _envelope(canvas);
          canvas.restore();
        } else {
          for (var i = 0; i < 5; i++) {
            final life = _ramp(p, 0.66 + i * 0.02, 0.98);
            _heart(
              canvas,
              to +
                  Offset((i - 2) * 24.0, -238 - 34 * life + (i - 2).abs() * 9) *
                      scale,
              7 * scale,
              math.sin(life * math.pi),
              i,
            );
          }
        }
    }
  }

  void _envelope(Canvas canvas) {
    final line = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-26, -18, 52, 36), const Radius.circular(6));
    canvas.drawRRect(body, Paint()..color = Colors.white);
    canvas.drawRRect(body, line);
    canvas.drawPath(
        Path()
          ..moveTo(-24, -15)
          ..lineTo(0, 5)
          ..lineTo(24, -15),
        line);
    canvas.drawPath(
        heartPath(const Offset(0, 5), 7), Paint()..color = AppColors.red);
  }

  void _heart(Canvas canvas, Offset at, double r, double alpha, int tone,
      {bool outlined = false}) {
    if (r <= 0) return;
    final color =
        const [AppColors.red, AppColors.blush, Color(0xFFFF6F91)][tone % 3];
    final path = heartPath(at, r);
    canvas.drawPath(
        path, Paint()..color = color.withValues(alpha: alpha.clamp(0, 1)));
    canvas.drawPath(
      path,
      Paint()
        ..color = (outlined ? AppColors.ink : Colors.white)
            .withValues(alpha: alpha.clamp(0, 1))
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = outlined ? r * 0.16 : r * 0.2,
    );
  }

  // The place -------------------------------------------------------------

  /// The line between the two of them.
  Path _seam(Size size) {
    final w = size.width, h = size.height;
    return Path()
      ..moveTo(w / 2, 0)
      ..cubicTo(w * 0.54, h * 0.2, w * 0.46, h * 0.42, w / 2, h * 0.62)
      ..cubicTo(w * 0.53, h * 0.76, w * 0.48, h * 0.9, w / 2, h);
  }

  /// Night, or morning, pulled down over your side by hand.
  void _bedtime(Canvas canvas, Size size) {
    final waking = me.mood == FaceMood.asleep;
    final t = pull.clamp(0.0, 1.0);
    final w = size.width;
    canvas
      ..save()
      ..clipPath(
        partner == null
            ? (Path()..addRect(Offset.zero & size))
            : (_seam(size)
              ..lineTo(0, size.height)
              ..lineTo(0, 0)
              ..close()),
      )
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..color = (waking ? AppColors.dawn : AppColors.night).withValues(
            alpha: 0.78 * t,
          ),
      );
    final at = Offset(w * 0.25, -40 + (math.max(top, 74) * 0.62 + 40) * t);
    // The string it hangs on.
    canvas.drawLine(
      Offset(at.dx, 0),
      at,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..strokeWidth = 2,
    );
    if (waking) {
      for (var i = 0; i < 10; i++) {
        final ray = Offset.fromDirection(i * math.pi / 5 + t * 1.4);
        canvas.drawLine(
          at + ray * 27,
          at + ray * (30 + 7 * t),
          Paint()
            ..color = AppColors.sun
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 4.5,
        );
      }
      canvas.drawCircle(at, 21, Paint()..color = AppColors.sun);
    } else {
      final random = math.Random(3);
      for (var i = 0; i < 9; i++) {
        canvas.drawPath(
          starPath(
            Offset(
              random.nextDouble() * w / 2,
              random.nextDouble() * size.height * 0.5 * t,
            ),
            3.0 + 2 * (i % 3),
          ),
          Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: t * 0.9),
        );
      }
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: at, radius: 22)),
          Path()..addOval(
            Rect.fromCircle(center: at.translate(11, -7), radius: 19),
          ),
        ),
        Paint()..color = const Color(0xFFFFE9A8),
      );
    }
    canvas.restore();
  }

  void _sky(Canvas canvas, Size size, double feet) {
    final w = size.width, h = size.height;
    final seam = _seam(size);
    final theirSide = Path.from(seam)
      ..lineTo(w, h)
      ..lineTo(w, 0)
      ..close();
    void half(PartnerScene scene, Rect area, int seed) {
      canvas.drawRect(area, Paint()..color = sceneLight(scene));
      _weather(canvas, scene, area, seed);
      final dark = scene == PartnerScene.night || scene == PartnerScene.evening;
      final far = switch (scene) {
        PartnerScene.night => const Color(0xFF45418A),
        PartnerScene.evening => const Color(0xFF9670BF),
        PartnerScene.dawn => const Color(0xFFFFE3C2),
        _ => const Color(0xFFD9F3D0),
      };
      final near = switch (scene) {
        PartnerScene.night => const Color(0xFF5E58A8),
        PartnerScene.evening => const Color(0xFFB08ACF),
        PartnerScene.dawn => const Color(0xFFCDEBC0),
        _ => AppColors.mint,
      };
      canvas.drawOval(
          Rect.fromLTRB(-w * 0.5, feet - h * 0.13, w * 0.8, h * 1.5),
          Paint()..color = far);
      canvas.drawOval(
          Rect.fromLTRB(w * 0.2, feet - h * 0.11, w * 1.5, h * 1.5),
          Paint()..color = far);
      canvas.drawOval(Rect.fromLTRB(-w * 0.3, feet - 26, w * 1.3, h * 1.7),
          Paint()..color = near);
      for (final (i, x) in const [0.06, 0.44, 0.57, 0.95].indexed) {
        final at = Offset(w * x, feet + 14 + (i.isEven ? 0 : 7));
        canvas.drawPath(
            heartPath(at, 5),
            Paint()
              ..color = dark ? const Color(0xFFFFB3CB) : AppColors.blush);
      }
    }

    half(me.scene, Rect.fromLTWH(0, 0, w, h), 1);
    final theirs = partner?.scene;
    if (theirs == null) return;
    // Split even under the same sky: each still has a side of their own.
    canvas.save();
    canvas.clipPath(theirSide);
    half(theirs, Rect.fromLTWH(w / 2 - 14, 0, w / 2 + 14, h), 2);
    canvas.restore();
    // A soft edge keeps the white line clear on a pale sky.
    for (final (color, wide) in [
      (AppColors.ink.withValues(alpha: 0.16), 9.0),
      (Colors.white, 4.0),
    ]) {
      canvas.drawPath(
        seam,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = wide,
      );
    }
  }

  void _weather(Canvas canvas, PartnerScene scene, Rect area, int seed) {
    final t = frame.time;
    final wide = area.width > area.height * 0.9;
    final edge = seed == 1 ? area.left + (wide ? 40.0 : 28.0) : area.right - 34;
    final deep = top + area.height * 0.1;
    // The one you pull down takes its place.
    final shown = seed == 1 ? (1 - pull * 3).clamp(0.0, 1.0) : 1.0;
    if (scene == PartnerScene.night || scene == PartnerScene.evening) {
      final moon = Offset(edge, deep);
      final random = math.Random(seed * 7);
      for (var i = 0; i < 16; i++) {
        final at = Offset(area.left + random.nextDouble() * area.width,
            random.nextDouble() * area.height * 0.62);
        if ((at - moon).distance < 30) continue;
        // Names, times and notes are written here.
        final fromName = math.min((at.dx - area.right * 0.25).abs(),
            (at.dx - area.right * 0.75).abs());
        if (at.dy < top && fromName < 120) continue;
        final glow = 0.45 + 0.45 * math.sin(t * 1.4 + i * 2);
        canvas.drawPath(
            starPath(at, 3 + 3.0 * (i % 3)),
            Paint()
              ..color = const Color(0xFFFFE9A8)
                  .withValues(alpha: glow.clamp(0.25, 0.9)));
      }
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: moon, radius: 15)),
          Path()
            ..addOval(
                Rect.fromCircle(center: moon.translate(8, -5), radius: 13)),
        ),
        Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: shown),
      );
      return;
    }
    canvas.drawCircle(
        Offset(edge, deep),
        15,
        Paint()..color = const Color(0xFFFFD866).withValues(alpha: shown));
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.85);
    for (final (x, y, k) in const [(0.3, 0.02, 1.0), (0.78, 0.17, 0.8)]) {
      final at = Offset(
        area.left + area.width * x + 7 * math.sin(t * 0.25 + x * 9),
        top + area.height * y,
      );
      canvas.drawCircle(at, 11 * k, cloud);
      canvas.drawCircle(at.translate(13 * k, -6 * k), 14 * k, cloud);
      canvas.drawCircle(at.translate(28 * k, 0), 11 * k, cloud);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(at.dx - 10 * k, at.dy - 2 * k, 48 * k, 13 * k),
              Radius.circular(7 * k)),
          cloud);
    }
  }

  void _missing(Canvas canvas, Offset at, double scale) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    canvas.translate(-140, -294);
    final person = Path.combine(
      PathOperation.union,
      Path()
        ..addRRect(RRect.fromRectAndRadius(
            const Rect.fromLTWH(98, 46, 84, 92), const Radius.circular(42))),
      Path()
        ..addRRect(RRect.fromRectAndRadius(
            const Rect.fromLTWH(96, 130, 88, 164), const Radius.circular(34))),
    );
    canvas.drawPath(
        person, Paint()..color = Colors.white.withValues(alpha: 0.55));
    final dash = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.4;
    for (final metric in person.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 17) {
        canvas.drawPath(metric.extractPath(d, d + 9), dash);
      }
    }
    canvas.drawPath(
        heartPath(const Offset(140, 190), 17), Paint()..color = AppColors.red);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.aside != aside ||
      old.pull != pull ||
      old.pet != pet ||
      old.partner?.figure != partner?.figure ||
      old.partner?.clothes != partner?.clothes ||
      old.partner?.mood != partner?.mood ||
      old.partner?.scene != partner?.scene ||
      old.me.figure != me.figure ||
      old.me.clothes != me.clothes ||
      old.me.mood != me.mood ||
      old.me.scene != me.scene ||
      old.top != top ||
      old.bottom != bottom;
}

/// Where both people are at one moment of a gesture.
class _Act {
  const _Act({
    required this.near,
    required this.sep,
    required this.giver,
    required this.taker,
    this.share = 0.5,
  });

  /// 0 at their own spots, 1 at [sep] units apart.
  final double near;
  final double sep;

  /// How much of the walk the giver does.
  final double share;
  final FigurePose giver;
  final FigurePose taker;
}
