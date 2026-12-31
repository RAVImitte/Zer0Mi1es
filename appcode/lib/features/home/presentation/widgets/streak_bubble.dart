import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../streaks/streak.dart';

/// Read aloud with the card. It says what is there, never what might be lost.
String streakWords(Streak streak) => streak.days == 1
    ? '1 day so far'
    : '${streak.days} days in a row';

/// How many days in a row, on the edge of a card. It lights up once you have
/// both done today, and pops when the number grows.
class StreakBubble extends StatelessWidget {
  const StreakBubble({super.key, required this.streak});

  final Streak streak;

  @override
  Widget build(BuildContext context) {
    final lit = streak.today;
    final ink = lit ? AppColors.ink : AppColors.inkSoft;
    return TweenAnimationBuilder<double>(
      key: ValueKey(streak),
      tween: Tween(begin: 0.4, end: 1),
      duration: AppMotion.reduced(context)
          ? Duration.zero
          : const Duration(milliseconds: 520),
      curve: Curves.elasticOut,
      builder: (context, size, child) =>
          Transform.scale(scale: size, child: child),
      child: Container(
        height: 23,
        padding: const EdgeInsets.fromLTRB(5, 0, 7, 0),
        decoration: BoxDecoration(
          color: lit ? AppColors.sun : AppColors.stock,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ink, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(size: const Size(12, 15), painter: _Flame(lit: lit)),
            const SizedBox(width: 3),
            Text(
              '${streak.days}',
              textScaler: TextScaler.noScaling,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: ink,
                fontSize: 13,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Flame extends CustomPainter {
  const _Flame({required this.lit});

  final bool lit;

  static Path _shape(Size size, double by, double drop) {
    final w = size.width * by, h = size.height * by;
    return (Path()
          ..moveTo(w * 0.52, 0)
          ..cubicTo(w * 0.6, h * 0.24, w, h * 0.38, w, h * 0.66)
          ..cubicTo(w, h * 0.88, w * 0.78, h, w * 0.5, h)
          ..cubicTo(w * 0.22, h, 0, h * 0.88, 0, h * 0.64)
          ..cubicTo(0, h * 0.48, w * 0.12, h * 0.4, w * 0.2, h * 0.28)
          ..quadraticBezierTo(w * 0.27, h * 0.42, w * 0.38, h * 0.4)
          ..cubicTo(w * 0.5, h * 0.32, w * 0.42, h * 0.14, w * 0.52, 0)
          ..close())
        .shift(Offset((size.width - w) / 2, size.height - h - drop));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _shape(size, 1, 0),
      Paint()..color = lit ? AppColors.red : const Color(0xFFCDB6D1),
    );
    canvas.drawPath(
      _shape(size, 0.52, 1.4),
      Paint()..color = lit ? AppColors.sun : AppColors.stock,
    );
  }

  @override
  bool shouldRepaint(_Flame old) => old.lit != lit;
}
