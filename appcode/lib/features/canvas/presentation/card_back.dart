import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/presentation/figure_painter.dart';
import '../data/canvas_repository.dart';
import '../domain/stroke.dart';

/// Width over height of every card in the deck.
const kCardAspect = 0.66;

final cardBackProvider = FutureProvider<List<Stroke>>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return const [];
  final mural = await ref.watch(canvasRepositoryProvider).load(coupleId);
  return mural == null ? const [] : strokesFrom(mural.strokes);
});

/// The couple's own drawing, printed on the back of every card.
class CardBack extends ConsumerWidget {
  const CardBack({super.key, this.radius = AppRadii.handCard});

  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      CardBackFace(strokes: ref.watch(cardBackProvider).value, radius: radius);
}

class CardBackFace extends StatelessWidget {
  const CardBackFace({super.key, this.strokes, this.radius = AppRadii.handCard});

  final List<Stroke>? strokes;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final drawn = strokes ?? const <Stroke>[];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
              color: AppColors.shadow, blurRadius: 12, offset: Offset(0, 5)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: AppColors.red,
          child: CustomPaint(
            painter: drawn.isEmpty ? const _PlainBack() : null,
            foregroundPainter: const _BackFrame(),
            child: drawn.isEmpty
                ? const SizedBox.expand()
                : RepaintBoundary(
                    child: CustomPaint(
                      painter: StrokesPainter(drawn),
                      child: const SizedBox.expand(),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _BackFrame extends CustomPainter {
  const _BackFrame();

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.width * 0.06;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(inset),
        Radius.circular(inset * 0.9),
      ),
      Paint()
        ..color = AppColors.stock
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.018,
    );
  }

  @override
  bool shouldRepaint(_BackFrame old) => false;
}

/// Before anyone draws: two hearts, leaning together.
class _PlainBack extends CustomPainter {
  const _PlainBack();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    void heart(double dx, double dy, double r, double turn, Color color) {
      canvas.save();
      canvas.translate(size.width / 2 + dx * w, size.height / 2 + dy * w);
      canvas.rotate(turn);
      canvas.drawPath(heartPath(Offset.zero, r * w), Paint()..color = color);
      canvas.restore();
    }

    heart(-0.12, -0.1, 0.2, -0.22, AppColors.blush);
    heart(0.13, 0.12, 0.2, 0.2, AppColors.stock);
  }

  @override
  bool shouldRepaint(_PlainBack old) => false;
}
