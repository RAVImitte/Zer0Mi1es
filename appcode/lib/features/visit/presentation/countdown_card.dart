import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../figure/domain/figure_pose.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../meetings/meeting.dart';
import '../../meetings/meeting_repository.dart';
import '../../people/data/people.dart';
import '../../today/presentation/providers/ritual_providers.dart';
import '../data/visit_repository.dart';

/// From this many days away they start walking towards each other.
const _farAway = 45;

/// 0 is as far apart as the card allows, 1 is hand in hand.
double closeness(int daysLeft) =>
    1 - ((daysLeft - 1) / (_farAway - 1)).clamp(0.0, 1.0);

/// Everything between the two of them is measured in the size they are drawn
/// at, never in the width of the card, so the same number of days looks the same
/// on every screen.
const _farApart = 400.0;
const _handInHand = 186.0;
const _hugged = 88.0;

/// From the middle of one of them to the middle of the other.
double apartFor(int? daysLeft) => switch (daysLeft) {
  null => _farApart,
  0 => _hugged,
  final days => _farApart + (_handInHand - _farApart) * closeness(days),
};

/// How far each dot is from the heart. The same on both sides, evenly spaced,
/// and always ending just as far from their shoes.
List<double> dotsFor(double apart) {
  const first = 34.0, gap = 22.0, shoes = 66.0;
  final room = apart / 2 - shoes - first;
  if (room < 0) return const [];
  final count = (room / gap).round() + 1;
  return [
    for (var i = 0; i < count; i++)
      first + (count == 1 ? room / 2 : room * i / (count - 1)),
  ];
}

/// How long until they meet, told by how close the two of them stand.
class CountdownCard extends ConsumerWidget {
  const CountdownCard({super.key, this.height = 208, this.onTap});

  final double height;

  /// Null where the card is already the whole page.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final visit = ref.watch(visitDateProvider).value;
    final days = visit == null
        ? null
        : daysUntil(visit, ref.watch(nowProvider));
    final stage = ref.watch(visitStageProvider);
    // Still in each other's arms until they have said how it was.
    final met = stage == VisitStage.ask || stage == VisitStage.together;
    final left = met
        ? 0
        : days == null || days < 0
        ? null
        : days;
    final mine = ref.watch(myFigureProvider);
    final theirs = ref.watch(partnerFigureProvider);
    final (big, line) = switch (left) {
      _ when stage == VisitStage.ask => (null, 'How was your visit?'),
      _ when met => ('Together', 'No countdown needed'),
      null => (null, 'When do you meet next?'),
      0 => ('Today!', 'You meet $partner'),
      1 => ('Tomorrow', 'You meet $partner on ${dayText(visit!)}'),
      final n => ('$n', 'days until you meet'),
    };
    final large = height > 260;
    Widget words() => Column(
      children: [
        if (big != null && left! > 1)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                big,
                style: text.displaySmall?.copyWith(
                  fontSize: large ? 96 : 66,
                  height: 0.95,
                  color: AppColors.red,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(line, style: text.titleLarge),
                  const SizedBox(height: 2),
                  Text(dayText(visit!), style: text.bodyLarge),
                ],
              ),
            ],
          )
        else ...[
          if (big != null)
            Text(
              big,
              style: text.displaySmall?.copyWith(
                fontSize: large ? 64 : 46,
                color: AppColors.red,
              ),
            ),
          Text(line, style: text.titleLarge),
        ],
        if (big == null && onTap != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.sun,
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Text(
              met ? 'Add your favourite photo' : 'Pick the day',
              style: text.labelLarge,
            ),
          ),
        ],
      ],
    );
    final still = AppMotion.reduced(context);
    return Semantics(
      button: onTap != null,
      label: left == null || met
          ? [?big, line].join('. ')
          : '${visitText(visit, ref.watch(nowProvider))}, ${dayText(visit!)}',
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.card),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: switch (left) {
            0 => AppColors.stock,
            != null && <= 7 => AppColors.dawn,
            _ => AppColors.morning,
          },
          borderRadius: BorderRadius.circular(AppRadii.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(left),
              // They walk to where they are today, once.
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 1300),
              curve: Curves.easeOut,
              builder: (context, walked, child) => CustomPaint(
                painter: _Meadow(
                  left: left,
                  walked: walked,
                  me: mine,
                  myClothes:
                      ref.watch(myClothesProvider) ??
                      Clothes.defaultFor(
                        ref.watch(myRoleProvider).value,
                        mine.gender,
                      ),
                  partner: theirs,
                  partnerClothes:
                      ref.watch(partnerClothesProvider) ??
                      Clothes.defaultFor(
                        ref.watch(partnerRoleProvider).value,
                        theirs.gender,
                      ),
                ),
                child: child,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(14, large ? 22 : 11, 14, 0),
                  child: SizedBox(
                    height: height * (large ? 0.3 : 0.35),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: words(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Meadow extends CustomPainter {
  const _Meadow({
    required this.left,
    required this.walked,
    required this.me,
    required this.myClothes,
    required this.partner,
    required this.partnerClothes,
  });

  final int? left;
  final double walked;
  final Figure me;
  final Clothes myClothes;
  final Figure partner;
  final Clothes partnerClothes;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas
      ..drawOval(
        Rect.fromLTWH(-w * 0.25, h * 0.76, w * 0.95, h * 0.7),
        Paint()..color = AppColors.mint,
      )
      ..drawOval(
        Rect.fromLTWH(w * 0.35, h * 0.8, w * 0.95, h * 0.6),
        Paint()..color = const Color(0xFFD6F0C6),
      );

    final ground = h * 0.94;
    // Room for the words above, and for the two of them at their furthest.
    final scale = math.min(h * 0.5 / 276, w / (_farApart + 250));
    final hugging = left == 0;
    final apart =
        (_farApart + (apartFor(left) - _farApart) * walked) * scale;
    final reach = left != null && left! <= 3 ? walked : 0.0;
    final step = walked >= 1 || left == null
        ? 0.0
        : math.sin(walked * math.pi * 7).abs() * 7 * (1 - walked);

    final myX = (w - apart) / 2, theirX = (w + apart) / 2;
    if (left == null || left! > 3) {
      canvas.save();
      canvas.translate(w / 2, ground);
      canvas.scale(scale);
      _path(canvas, apart / scale);
      canvas.restore();
    }

    void person(bool mine, {bool armOnly = false}) {
      canvas.save();
      canvas.translate(mine ? myX : theirX, ground);
      canvas.scale(mine ? -scale : scale, scale);
      canvas.translate(-FigureArt.feet.dx, -FigureArt.feet.dy);
      final who = mine ? me : partner;
      final art = FigureArt(
        figure: hugging ? who.copyWith(held: HeldThing.nothing) : who,
        clothes: mine ? myClothes : partnerClothes,
        mood: left == null ? FaceMood.calm : FaceMood.happy,
        pose: hugging
            ? FigurePose(wrap: walked, tilt: 0.1 * walked, blush: walked)
            : FigurePose(reach: reach, hop: step),
      );
      armOnly
          ? art.paintInnerArm(canvas)
          : art.paint(canvas, innerArm: !hugging, feelings: false);
      canvas.restore();
    }

    person(false);
    person(true);
    if (!hugging) return;
    person(false, armOnly: true);
    person(true, armOnly: true);
    for (final (x, y, r) in const [
      (0.14, 0.5, 9.0), (0.24, 0.68, 6.0), (0.86, 0.48, 8.0), //
      (0.77, 0.66, 6.5), (0.1, 0.78, 5.0), (0.91, 0.76, 5.0),
    ]) {
      canvas.drawPath(
        heartPath(Offset(w * x, h * y), r * walked),
        Paint()..color = AppColors.red,
      );
    }
  }

  /// What is still between them: a heart, and dots that lead to each of them.
  void _path(Canvas canvas, double apart) {
    final dots = dotsFor(apart);
    final end = dots.isEmpty ? 1.0 : dots.last;
    final dot = Paint()..color = AppColors.ink.withValues(alpha: 0.55);
    for (final x in dots) {
      final y = -16 - 22 * (1 - x * x / (end * end));
      canvas
        ..drawCircle(Offset(-x, y), 5, dot)
        ..drawCircle(Offset(x, y), 5, dot);
    }
    final heart = heartPath(const Offset(0, -42), 20);
    canvas
      ..drawPath(heart, Paint()..color = AppColors.red)
      ..drawPath(
        heart,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4,
      );
  }

  @override
  bool shouldRepaint(_Meadow old) =>
      old.walked != walked ||
      old.left != left ||
      old.me != me ||
      old.partner != partner ||
      old.myClothes != myClothes ||
      old.partnerClothes != partnerClothes;
}
