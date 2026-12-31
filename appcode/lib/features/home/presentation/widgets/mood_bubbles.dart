import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../figure/domain/figure.dart';
import '../../../figure/presentation/figure_painter.dart';
import '../home_copy.dart';

/// Your moods, rising out of your own head like thoughts. Each one is you,
/// feeling that way. Tap one and you become it.
class MoodBubbles extends StatelessWidget {
  const MoodBubbles({
    super.key,
    required this.open,
    required this.figure,
    required this.clothes,
    required this.selected,
    required this.head,
    required this.onPick,
  });

  /// 0 closed, 1 all out.
  final double open;
  final Figure figure;
  final Clothes clothes;
  final String? selected;

  /// The top of your head, where the thoughts come from.
  final Offset head;
  final ValueChanged<String> onPick;

  static const _round = 56.0;

  /// The small ones between the head and the first row.
  static const _trail = 26.0;

  static int _perRow(double width) =>
      width >= kMoods.length * 74 ? kMoods.length : (kMoods.length + 1) ~/ 2;

  static double _tall(double text) => _round + 15 * text + 7;

  /// How much of the top of the scene they need.
  static double heightFor(double width, double text) =>
      8 +
      (kMoods.length / _perRow(width)).ceil() * _tall(text) +
      _trail;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final text = MediaQuery.textScalerOf(context).scale(1);
      final perRow = _perRow(box.maxWidth);
      final cell = math.min(92.0, (box.maxWidth - 8) / perRow);
      final tall = _tall(text);
      final chosen = selected == 'Overwhelmed' ? 'Angry' : selected;
      Widget bubble(int i, String mood) {
        final row = i ~/ perRow;
        final inRow = math.min(perRow, kMoods.length - row * perRow);
        final column = i - row * perRow - (inRow - 1) / 2;
        final begin = i * 0.055;
        final grown = Curves.easeOutBack.transform(
          ((open - begin) / 0.6).clamp(0.0, 1.0),
        );
        final at = Offset(
          box.maxWidth / 2 + column * cell,
          8 + row * tall + tall / 2,
        );
        // They start at your head and drift to their place.
        final from = Offset.lerp(head, at, 0.35 + 0.65 * grown)!;
        return Positioned(
          left: from.dx - cell / 2,
          top: from.dy - tall / 2,
          width: cell,
          height: tall,
          child: Transform.scale(
            scale: math.max(0, grown),
            child: _Bubble(
              mood: mood,
              figure: figure,
              clothes: clothes,
              selected: mood == chosen,
              onTap: () => onPick(mood),
            ),
          ),
        );
      }

      final rows = (kMoods.length / perRow).ceil();
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _Trail(
                  from: head,
                  to: Offset(
                    math.max(head.dx + 10, cell * 0.9),
                    8 + rows * tall + 2,
                  ),
                  open: open,
                ),
              ),
            ),
          ),
          for (final (i, mood) in kMoods.indexed) bubble(i, mood),
        ],
      );
    },
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.mood,
    required this.figure,
    required this.clothes,
    required this.selected,
    required this.onTap,
  });

  final String mood;
  final Figure figure;
  final Clothes clothes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: mood,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: MoodBubbles._round,
            height: MoodBubbles._round,
            decoration: BoxDecoration(
              color: selected ? AppColors.sun : AppColors.stock,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.ink,
                width: selected ? 3 : 2,
              ),
            ),
            child: Center(
              child: FigureHead(
                figure: figure.copyWith(held: HeldThing.nothing),
                clothes: clothes,
                mood: faceForMood(mood),
                size: 44,
              ),
            ),
          ),
          Positioned(
            left: 1,
            right: 1,
            bottom: 3,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.ink : AppColors.stock,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    mood,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The little bubbles that say "thinking".
class _Trail extends CustomPainter {
  const _Trail({required this.from, required this.to, required this.open});

  final Offset from;
  final Offset to;
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, r) in const [3.5, 5.5, 8.0].indexed) {
      final grown = ((open - i * 0.08) / 0.25).clamp(0.0, 1.0);
      if (grown <= 0) continue;
      final at = Offset.lerp(from, to, 0.12 + i * 0.36)!;
      canvas
        ..drawCircle(at, r * grown, Paint()..color = AppColors.stock)
        ..drawCircle(
          at,
          r * grown,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
  }

  @override
  bool shouldRepaint(_Trail old) =>
      old.from != from || old.to != to || old.open != open;
}
