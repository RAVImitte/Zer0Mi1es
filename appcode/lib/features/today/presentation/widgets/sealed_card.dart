import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/play_card.dart';
import '../../../figure/presentation/figure_painter.dart';

enum Sealed { answer, photo }

/// The partner's card, there but locked until yours is in. What shows through
/// is made up: the real thing has not left the server yet.
class SealedCard extends StatefulWidget {
  const SealedCard({
    super.key,
    required this.what,
    required this.label,
    required this.action,
    this.onTap,
  });

  final Sealed what;

  /// Read out in full, as in "Mira's photo, locked".
  final String label;
  final String action;
  final VoidCallback? onTap;

  @override
  State<SealedCard> createState() => _SealedCardState();
}

class _SealedCardState extends State<SealedCard>
    with SingleTickerProviderStateMixin {
  late final _wiggle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.idle && !AppMotion.reduced(context)) {
      _wiggle.repeat();
    } else {
      _wiggle.stop();
    }
  }

  @override
  void dispose() {
    _wiggle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    label: '${widget.label}. ${widget.action}',
    excludeSemantics: true,
    onTap: widget.onTap,
    child: SizedBox.expand(
      child: PlayCard(
        radius: AppRadii.handCard,
        padding: EdgeInsets.zero,
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        child: CustomPaint(
          painter: _Hint(widget.what),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _wiggle,
                      builder: (context, lock) {
                        // A short rattle, then a long rest.
                        final t = _wiggle.value / 0.18;
                        final turn = t >= 1
                            ? 0.0
                            : math.sin(t * math.pi * 6) * 0.14 * (1 - t);
                        return Transform.rotate(
                          angle: turn,
                          alignment: Alignment.topCenter,
                          child: lock,
                        );
                      },
                      child: const FractionallySizedBox(
                        widthFactor: 0.56,
                        child: AspectRatio(
                          aspectRatio: 0.86,
                          child: CustomPaint(painter: HeartLock()),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.sun,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                  child: Text(
                    widget.action,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A heart with a shackle and a keyhole.
class HeartLock extends CustomPainter {
  const HeartLock();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 86, size.height / 100);
    final ink = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final shackle = Path()
      ..moveTo(26, 50)
      ..lineTo(26, 28)
      ..cubicTo(26, 4, 60, 4, 60, 28)
      ..lineTo(60, 50);
    canvas
      ..drawPath(shackle, ink..strokeWidth = 17)
      ..drawPath(
        shackle,
        Paint()
          ..color = AppColors.sun
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7,
      );
    final heart = Path()
      ..moveTo(43, 96)
      ..cubicTo(8, 72, 2, 58, 6, 46)
      ..cubicTo(11, 30, 34, 30, 43, 46)
      ..cubicTo(52, 30, 75, 30, 80, 46)
      ..cubicTo(84, 58, 78, 72, 43, 96)
      ..close();
    canvas
      ..drawPath(heart, Paint()..color = AppColors.red)
      ..drawPath(heart, ink..strokeWidth = 5)
      ..drawCircle(const Offset(43, 58), 6.5, Paint()..color = AppColors.stock)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(40, 58, 6, 17),
          const Radius.circular(3),
        ),
        Paint()..color = AppColors.stock,
      );
  }

  @override
  bool shouldRepaint(HeartLock old) => false;
}

/// Something soft behind the lock, so there is clearly a thing to unlock.
class _Hint extends CustomPainter {
  const _Hint(this.what);

  final Sealed what;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final w = size.width, h = size.height;
    canvas
      ..save()
      ..clipRect(all);
    Paint soft(Color color, double blur) => Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    switch (what) {
      case Sealed.photo:
        canvas
          ..drawRect(
            all,
            Paint()
              ..shader = ui.Gradient.linear(
                Offset.zero,
                Offset(0, h),
                [AppColors.afternoon, AppColors.blush],
              ),
          )
          ..drawCircle(Offset(w * 0.76, h * 0.2), w * 0.16, soft(AppColors.sun, 9))
          ..drawOval(
            Rect.fromLTWH(-w * 0.3, h * 0.62, w * 1.1, h * 0.6),
            soft(AppColors.mint, 12),
          )
          ..drawOval(
            Rect.fromLTWH(w * 0.35, h * 0.7, w, h * 0.5),
            soft(AppColors.red.withValues(alpha: 0.35), 14),
          );
      case Sealed.answer:
        canvas.drawRect(all, Paint()..color = AppColors.stock);
        var y = h * 0.09;
        for (final share in const [0.72, 0.8, 0.55, 0.76, 0.68, 0.8, 0.4]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.1, y, w * share, h * 0.05),
              Radius.circular(h),
            ),
            soft(AppColors.blush, 3.5),
          );
          y += h * 0.105;
        }
    }
    for (final (x, up, r) in const [
      (0.16, 0.16, 5.0), (0.86, 0.5, 4.0), (0.13, 0.6, 3.6), //
    ]) {
      canvas.drawPath(
        heartPath(Offset(w * x, h * up), r),
        Paint()..color = AppColors.red.withValues(alpha: 0.5),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Hint old) => old.what != what;
}
