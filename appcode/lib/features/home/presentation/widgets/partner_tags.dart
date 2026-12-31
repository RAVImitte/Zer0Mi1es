import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../figure/domain/figure.dart';
import 'couple_stage.dart';

/// Lines from your partner to the words for what you see: how they feel, and
/// what they have on.
class PartnerTags extends StatelessWidget {
  const PartnerTags({
    super.key,
    required this.open,
    required this.place,
    required this.mood,
    required this.clothes,
    required this.dressed,
  });

  /// 0 closed, 1 every line drawn.
  final double open;
  final StagePlace place;

  /// "Asleep", or null when they never set one.
  final String? mood;
  final Clothes clothes;
  final bool dressed;

  static String feeling(String? mood) => switch (mood) {
    null => 'No mood set',
    'Asleep' => 'Asleep',
    _ => 'Feeling ${mood.toLowerCase()}',
  };

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context).scale(1);
    final pieces = clothes.pieces;
    final tags = <({Offset at, String words, Color? cloth})>[
      (at: place.onTheirs(112, 98), words: feeling(mood), cloth: null),
      if (!dressed)
        (
          at: place.onTheirs(120, 176),
          words: 'No outfit yet today',
          cloth: null,
        )
      else ...[
        (at: place.onTheirs(120, 170), words: pieces.first, cloth: clothes.top),
        if (pieces.length > 1)
          (
            at: place.onTheirs(127, 246),
            words: pieces.last,
            cloth: clothes.bottom,
          ),
      ],
    ];
    final high = 27 + 13 * text;
    // The words sit level with what they name, but never on each other.
    final middles = [for (final tag in tags) tag.at.dy];
    for (var i = middles.length - 2; i >= 0; i--) {
      middles[i] = math.min(middles[i], middles[i + 1] - high - 8);
    }
    final edge = place.size.width * 0.49;
    double step(int i, double from, double to) =>
        ((open - i * 0.14 - from) / (to - from)).clamp(0.0, 1.0);
    return Semantics(
      container: true,
      liveRegion: true,
      label: tags.map((tag) => tag.words).join('. '),
      excludeSemantics: true,
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _Lines([
                  for (final (i, tag) in tags.indexed)
                    (
                      from: tag.at,
                      to: Offset(edge - 6, middles[i]),
                      drawn: step(i, 0, 0.36),
                    ),
                ]),
              ),
            ),
            for (final (i, tag) in tags.indexed)
              Positioned(
                left: 10,
                top: middles[i] - high / 2,
                width: edge - 10,
                height: high,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Transform.scale(
                    alignment: Alignment.centerRight,
                    scale: Curves.easeOutBack.transform(step(i, 0.3, 0.7)),
                    child: _Tag(words: tag.words, cloth: tag.cloth),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.words, this.cloth});

  final String words;
  final Color? cloth;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerRight,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.stock,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (cloth case final cloth?) ...[
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: cloth,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink, width: 2),
              ),
            ),
            const SizedBox(width: 7),
          ],
          Text(
            words,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    ),
  );
}

class _Lines extends CustomPainter {
  const _Lines(this.lines);

  final List<({Offset from, Offset to, double drawn})> lines;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (:from, :to, :drawn) in lines) {
      if (drawn <= 0) continue;
      // Sideways first, then to the height of the words.
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(from.dx + (to.dx - from.dx) * 0.55, to.dy)
        ..lineTo(to.dx, to.dy);
      final whole = path.computeMetrics().first;
      final part = whole.extractPath(0, whole.length * drawn);
      for (final (color, wide) in const [
        (Colors.white, 6.0),
        (AppColors.ink, 2.5),
      ]) {
        canvas.drawPath(
          part,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = wide,
        );
      }
      canvas
        ..drawCircle(from, 7, Paint()..color = Colors.white)
        ..drawCircle(from, 4.5, Paint()..color = AppColors.red);
    }
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}
