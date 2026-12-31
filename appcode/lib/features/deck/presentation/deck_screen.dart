import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/stock_row.dart';
import '../../../core/widgets/table_page.dart';
import '../../canvas/presentation/card_back.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../people/data/people.dart';
import '../../today/presentation/widgets/photo_sheets.dart';
import '../data/deck_repository.dart';
import '../domain/kept_day.dart';

class DeckScreen extends ConsumerStatefulWidget {
  const DeckScreen({super.key});

  @override
  ConsumerState<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends ConsumerState<DeckScreen> {
  final _random = Random();
  KeptDay? _drawn;
  bool _up = false;

  /// Turn the old card down, then turn a different one up.
  Future<void> _draw(List<KeptDay> days) async {
    HapticFeedback.mediumImpact();
    if (_up) {
      setState(() => _up = false);
      await Future<void>.delayed(
          AppMotion.reduced(context) ? AppMotion.fast : AppMotion.flip);
      if (!mounted) return;
    }
    final others = days.where((d) => d.date != _drawn?.date).toList();
    final pool = others.isEmpty ? days : others;
    setState(() {
      _drawn = pool[_random.nextInt(pool.length)];
      _up = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(deckProvider);
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final days = deck.value;
    if (days == null) {
      return TablePage(
        title: 'Your days',
        child: deck.hasError
            ? TableMessage.failed(
                title: 'Your days didn’t load',
                onRetry: () => ref.invalidate(deckProvider),
              )
            : const TableLoading(label: 'Loading your days'),
      );
    }
    if (days.isEmpty) {
      return const TablePage(
        title: 'Your days',
        child: TableMessage(
          title: 'No days yet',
          body: 'When you both answer a question, that day is kept here.',
        ),
      );
    }
    final text = Theme.of(context).textTheme;
    final drawn = _drawn;
    return TablePage(
      title: 'Your days',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 400,
            child: FlipCard(
              faceUp: _up && drawn != null,
              front: drawn == null
                  ? const SizedBox.shrink()
                  : SizedBox.expand(
                      child: PlayCard(
                        padding: EdgeInsets.zero,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(18),
                          child: DayDetails(day: drawn, partner: partner),
                        ),
                      ),
                    ),
              back: Center(
                child: AspectRatio(
                  aspectRatio: kCardAspect,
                  child: Semantics(
                    label: 'Open a day',
                    button: true,
                    onTap: () => _draw(days),
                    child: GestureDetector(
                      onTap: () => _draw(days),
                      child: const CardBack(radius: AppRadii.card),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          DeckButton(
            label: _up ? 'Surprise us again' : 'Surprise us with a day',
            onPressed: days.length == 1 && _up ? null : () => _draw(days),
          ),
          const SizedBox(height: 32),
          Text(days.length == 1 ? '1 day kept' : '${days.length} days kept',
              style: text.titleLarge?.copyWith(color: AppColors.onTable)),
          const SizedBox(height: 12),
          PlayCard(
            padding: EdgeInsets.zero,
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: days.length,
              itemBuilder: (context, i) => StockRow(
                label: days[i].question,
                detail: dayText(days[i].date),
                last: i == days.length - 1,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DayPage(day: days[i], partner: partner),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DayPage extends StatelessWidget {
  const DayPage({super.key, required this.day, required this.partner});

  final KeptDay day;
  final String partner;

  @override
  Widget build(BuildContext context) => TablePage(
        title: dayText(day.date),
        child: PlayCard(child: DayDetails(day: day, partner: partner)),
      );
}

class DayDetails extends ConsumerWidget {
  const DayDetails({super.key, required this.day, required this.partner});

  final KeptDay day;
  final String partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final myFigure = ref.watch(myFigureProvider);
    final partnerFigure = ref.watch(partnerFigureProvider);
    Widget side(String name, String answer, String? guess, String guesser) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name,
                style: text.titleMedium?.copyWith(color: AppColors.red)),
            const SizedBox(height: 2),
            Text(answer, style: text.bodyLarge),
            if (guess != null) ...[
              const SizedBox(height: 4),
              Text('$guesser guessed: $guess',
                  style: text.bodyMedium?.copyWith(color: AppColors.inkSoft)),
            ],
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(dayText(day.date),
            style: text.labelMedium?.copyWith(color: AppColors.inkSoft)),
        const SizedBox(height: 4),
        Text(day.question, style: text.headlineMedium),
        const SizedBox(height: 18),
        side(partner, day.partnerAnswer, day.myGuess, 'You'),
        const SizedBox(height: 16),
        side('You', day.myAnswer, day.partnerGuess, partner),
        if (day.myPhoto != null && day.partnerPhoto != null) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (i, (path, label)) in [
                (day.partnerPhoto!, '$partner’s photo'),
                (day.myPhoto!, 'Your photo'),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    image: true,
                    label: label,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.field),
                      child: ColoredBox(
                        color: AppColors.table,
                        child: AspectRatio(
                          aspectRatio: 0.8,
                          child: PrivatePhoto(path: path, width: 180),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
        if (day.myClothes != null && day.partnerClothes != null) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (name, clothes) in [
                (partner, day.partnerClothes!),
                ('You', day.myClothes!),
              ])
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 150,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: FigurePainter(
                            figure: name == 'You' ? myFigure : partnerFigure,
                            clothes: clothes,
                            mood: FaceMood.happy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(clothes.words,
                          textAlign: TextAlign.center,
                          style: text.labelSmall),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
