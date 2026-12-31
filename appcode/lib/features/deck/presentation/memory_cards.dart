import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/widgets/play_card.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../people/data/people.dart';
import '../../today/presentation/widgets/photo_sheets.dart';
import '../domain/kept_day.dart';

/// Two prints side by side, yours first, each leaning its own way.
class _Prints extends StatelessWidget {
  const _Prints({
    required this.day,
    required this.partner,
    required this.height,
    required this.width,
  });

  final KeptDay day;
  final String partner;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      children: [
        for (final (i, (path, label)) in [
          (day.myPhoto!, 'Your photo'),
          (day.partnerPhoto!, '$partner’s photo'),
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Transform.rotate(
              angle: i == 0 ? -0.025 : 0.02,
              child: Semantics(
                image: true,
                label: label,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(5, 5, 5, 11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: ColoredBox(
                      color: AppColors.table,
                      child: SizedBox.expand(
                        child: PrivatePhoto(path: path, width: width),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// One day, shown large: your real photos, or what you both said.
class MemoryHero extends ConsumerWidget {
  const MemoryHero({
    super.key,
    required this.day,
    required this.partner,
    required this.onTap,
  });

  final KeptDay day;
  final String partner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    Widget said(Figure figure, Clothes? clothes, String words) => Row(
      children: [
        FigureHead(
          figure: figure.copyWith(held: HeldThing.nothing),
          clothes: clothes ?? Clothes.defaultFor(null, figure.gender),
          mood: FaceMood.happy,
          size: 46,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.table,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              words,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(height: 1.2),
            ),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: PlayCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (day.hasPhotos) ...[
              _Prints(day: day, partner: partner, height: 132, width: 170),
              const SizedBox(height: 12),
            ],
            Text(
              day.question,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(height: 1.15),
            ),
            if (day.hasPhotos)
              Text(
                dayText(day.date),
                style: text.labelMedium?.copyWith(color: AppColors.inkSoft),
              )
            else ...[
              const SizedBox(height: 8),
              said(ref.watch(myFigureProvider), day.myClothes, day.myAnswer),
              const SizedBox(height: 6),
              said(
                ref.watch(partnerFigureProvider),
                day.partnerClothes,
                day.partnerAnswer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One day among many.
class MemoryTile extends StatelessWidget {
  const MemoryTile({
    super.key,
    required this.day,
    required this.partner,
    required this.onTap,
  });

  final KeptDay day;
  final String partner;
  final VoidCallback onTap;

  static const _paper = [
    AppColors.morning,
    AppColors.mint,
    AppColors.dawn,
    AppColors.sun,
    AppColors.blush,
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final date = Text(
      dayText(day.date),
      style: text.labelMedium?.copyWith(
        color: day.hasPhotos ? AppColors.inkSoft : AppColors.ink,
      ),
    );
    return Semantics(
      button: true,
      child: PlayCard(
        radius: AppRadii.handCard,
        color: day.hasPhotos
            ? AppColors.stock
            : _paper[(day.date.day + day.date.month) % _paper.length],
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (day.hasPhotos) ...[
              _Prints(day: day, partner: partner, height: 82, width: 80),
              const SizedBox(height: 8),
            ],
            Expanded(
              child: Text(
                day.question,
                overflow: TextOverflow.fade,
                style: day.hasPhotos
                    ? text.labelMedium?.copyWith(height: 1.15)
                    : text.titleMedium?.copyWith(height: 1.15),
              ),
            ),
            const SizedBox(height: 4),
            date,
          ],
        ),
      ),
    );
  }
}
