import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../figure/domain/figure.dart';
import '../../figure/presentation/figure_painter.dart';
import '../../meetings/meeting.dart';
import '../../meetings/meeting_cards.dart';
import '../../meetings/meeting_repository.dart';
import '../../people/data/people.dart';
import '../../today/presentation/widgets/photo_sheets.dart';
import '../data/deck_repository.dart';
import '../domain/highlight.dart';
import '../domain/kept_day.dart';
import 'memory_cards.dart';
import 'pile.dart';

const _tiles = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 240,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  mainAxisExtent: 172,
);

/// Every visit, and every day they both answered: the best one large, the rest
/// by month.
class DeckScreen extends ConsumerWidget {
  const DeckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deck = ref.watch(deckProvider);
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final days = deck.value;
    if (days == null) {
      return TablePage(
        title: 'Memories',
        child: deck.hasError
            ? TableMessage.failed(
                title: 'Your memories didn’t load',
                onRetry: () => ref.invalidate(deckProvider),
              )
            : const TableLoading(label: 'Loading your memories'),
      );
    }
    final meetings = ref.watch(meetingsProvider).value ?? const <Meeting>[];
    if (days.isEmpty && meetings.isEmpty) {
      return const TablePage(
        title: 'Memories',
        child: TableMessage(
          title: 'No memories yet',
          body: 'When you both answer a question, that day is kept here.',
        ),
      );
    }
    final best = highlightOf(days, ref.watch(nowProvider));
    final count = days.length + meetings.length;
    final months = <String, List<KeptDay>>{};
    for (final day in days) {
      (months[monthText(day.date)] ??= []).add(day);
    }
    void open(KeptDay day, {List<KeptDay>? surprise}) =>
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                DayPage(day: day, partner: partner, surprise: surprise),
          ),
        );
    Widget heading(String words, {double top = 24}) => SliverPadding(
      padding: EdgeInsets.fromLTRB(20, top, 20, 10),
      sliver: SliverToBoxAdapter(child: SectionTitle(words)),
    );
    return TablePage(
      title: count == 1 ? '1 memory' : '$count memories',
      scroll: false,
      footer: days.length < 2
          ? null
          : DeckButton(
              label: 'Surprise us with a day',
              onPressed: () {
                HapticFeedback.mediumImpact();
                open(days[Random().nextInt(days.length)], surprise: days);
              },
            ),
      child: CustomScrollView(
        slivers: [
          if (meetings.isNotEmpty) ...[
            heading('When you met', top: 6),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: meetings.length == 1
                  ? SliverToBoxAdapter(
                      child: FromPile(
                        index: 0,
                        child: MeetingHero(
                          meeting: meetings.first,
                          partner: partner,
                        ),
                      ),
                    )
                  : SliverGrid.builder(
                      gridDelegate: _tiles,
                      itemCount: meetings.length,
                      itemBuilder: (context, i) => FromPile(
                        index: i,
                        child: MeetingTile(
                          meeting: meetings[i],
                          partner: partner,
                        ),
                      ),
                    ),
            ),
          ],
          if (best != null) ...[
            heading(best.why, top: meetings.isEmpty ? 6 : 24),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverToBoxAdapter(
                child: FromPile(
                  index: meetings.length,
                  child: MemoryHero(
                    day: best.day,
                    partner: partner,
                    onTap: () => open(best.day),
                  ),
                ),
              ),
            ),
          ],
          for (final MapEntry(key: month, value: kept) in months.entries) ...[
            heading(month),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid.builder(
                gridDelegate: _tiles,
                itemCount: kept.length,
                itemBuilder: (context, i) => FromPile(
                  index: meetings.length + 1 + i,
                  child: MemoryTile(
                    day: kept[i],
                    partner: partner,
                    onTap: () => open(kept[i]),
                  ),
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }
}

/// A heading straight on the table, with something small to tap beside it.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.words, {super.key, this.action, this.onAction});

  final String words;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            words,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: AppColors.onTable),
          ),
        ),
      ),
      if (action != null) DeckLink(label: action!, onPressed: onAction),
    ],
  );
}

/// One day in full. With [surprise], another can follow.
class DayPage extends StatefulWidget {
  const DayPage({
    super.key,
    required this.day,
    required this.partner,
    this.surprise,
  });

  final KeptDay day;
  final String partner;
  final List<KeptDay>? surprise;

  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  late var _day = widget.day;

  void _another() {
    HapticFeedback.mediumImpact();
    final others = [
      for (final day in widget.surprise!)
        if (day.date != _day.date) day,
    ];
    setState(() => _day = others[Random().nextInt(others.length)]);
  }

  @override
  Widget build(BuildContext context) => TablePage(
    title: dayText(_day.date),
    footer: (widget.surprise?.length ?? 0) < 2
        ? null
        : DeckButton(label: 'Another one', onPressed: _another),
    child: AnimatedSwitcher(
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.base,
      child: PlayCard(
        key: ValueKey(_day.date),
        child: DayDetails(day: _day, partner: widget.partner),
      ),
    ),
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
        side('You', day.myAnswer, day.partnerGuess, partner),
        const SizedBox(height: 16),
        side(partner, day.partnerAnswer, day.myGuess, 'You'),
        if (day.myPhoto != null && day.partnerPhoto != null) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (i, (path, label)) in [
                (day.myPhoto!, 'Your photo'),
                (day.partnerPhoto!, '$partner’s photo'),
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
                ('You', day.myClothes!),
                (partner, day.partnerClothes!),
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
