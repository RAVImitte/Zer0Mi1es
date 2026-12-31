import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../home/presentation/home_sheets.dart';
import '../domain/figure.dart';
import '../domain/looks.dart';
import 'figure_painter.dart';

/// Said wherever it is asked, before anything is saved.
class GenderHeading extends StatelessWidget {
  const GenderHeading({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text('Draw me as', style: text.titleMedium),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                'You can’t change this later',
                style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three little people to pick from, wearing your own skin tone.
class GenderRow extends StatelessWidget {
  const GenderRow({
    super.key,
    required this.selected,
    required this.skin,
    required this.onPick,
    this.size = 60,
  });

  final Gender? selected;
  final int skin;
  final ValueChanged<Gender> onPick;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final (i, gender) in Gender.values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: ChoiceCard(
                label: genderNames[gender]!,
                selected: selected == gender,
                onTap: () => onPick(gender),
                child: FigureHead(
                  figure: looksFor(gender)
                      .first
                      .copyWith(skin: skin, held: HeldThing.nothing),
                  clothes: Clothes.defaultFor(null, gender),
                  mood: selected == gender ? FaceMood.happy : FaceMood.calm,
                  size: size,
                ),
              ),
            ),
          ],
        ],
      );
}
