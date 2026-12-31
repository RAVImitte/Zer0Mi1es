import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_radii.dart';

/// A piece of card stock lying on the table.
class PlayCard extends StatelessWidget {
  const PlayCard({
    super.key,
    required this.child,
    this.color = AppColors.stock,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppRadii.card,
    this.angle = 0,
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Small tilt in radians, as if dropped by hand.
  final double angle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Transform.rotate(
      angle: angle,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: color,
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: AppColors.ink),
            child: onTap == null
                ? Padding(padding: padding, child: child)
                : InkWell(
                    onTap: onTap,
                    child: Padding(padding: padding, child: child),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Turns over on its long edge when [faceUp] changes.
class FlipCard extends StatelessWidget {
  const FlipCard({
    super.key,
    required this.faceUp,
    required this.front,
    required this.back,
  });

  final bool faceUp;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) {
      return AnimatedSwitcher(
        duration: AppMotion.fast,
        child: KeyedSubtree(key: ValueKey(faceUp), child: faceUp ? front : back),
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: faceUp ? 1 : 0),
      duration: AppMotion.flip,
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) {
        final showFront = t > 0.5;
        final angle = (showFront ? t - 1 : t) * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateY(angle),
          child: showFront ? front : back,
        );
      },
    );
  }
}

/// An empty place on the table where a card will go.
class CardPlace extends StatelessWidget {
  const CardPlace({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        child: CustomPaint(
          painter: const DashedCardPainter(),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadii.handCard),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: AppColors.onTable),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class DashedCardPainter extends CustomPainter {
  const DashedCardPainter({
    this.color = AppColors.onTable,
    this.radius = AppRadii.handCard,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1.5),
        Radius.circular(radius),
      ));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 15) {
        canvas.drawPath(metric.extractPath(at, at + 8), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedCardPainter old) =>
      old.color != color || old.radius != radius;
}
