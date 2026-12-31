import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radii.dart';
import '../../core/time/clock_provider.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/stock_row.dart';
import '../../core/widgets/table_page.dart';
import '../deck/data/deck_repository.dart';
import '../deck/domain/highlight.dart';
import '../deck/presentation/deck_screen.dart';
import '../deck/presentation/memory_cards.dart';
import '../deck/presentation/pile.dart';
import '../meetings/meeting.dart';
import '../meetings/meeting_cards.dart';
import '../meetings/meeting_repository.dart';

/// Everything they keep, as one pile. The last time they met lies on top, and
/// tapping the pile spreads all of it out.
class MemoryStack extends ConsumerStatefulWidget {
  const MemoryStack({super.key, required this.partner});

  final String partner;

  @override
  ConsumerState<MemoryStack> createState() => _MemoryStackState();
}

class _MemoryStackState extends ConsumerState<MemoryStack> {
  final _top = GlobalKey();

  void _spread() {
    HapticFeedback.lightImpact();
    final box = _top.currentContext!.findRenderObject()! as RenderBox;
    Navigator.of(context).push(
      PileRoute<void>(
        pile: box.localToGlobal(Offset.zero) & box.size,
        builder: (_) => const DeckScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(deckProvider);
    final days = deck.value;
    final now = ref.watch(nowProvider);
    final meetings = ref.watch(meetingsProvider).value ?? const <Meeting>[];
    final met = meetings.firstOrNull;
    final best = days == null ? null : highlightOf(days, now);
    if (met == null && best == null) return _none(days == null, deck.hasError);

    final count = meetings.length + (days?.length ?? 0);
    final shown = meetingToShow(meetings, now);
    final why = met == null
        ? best!.why
        : shown?.meeting.id == met.id
        ? shown!.why
        : 'The last time you met';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          why,
          action: count > 1 ? 'See all $count' : null,
          onAction: _spread,
        ),
        SizedBox(height: count > 1 ? 2 : 10),
        _Pile(
          under: (count - 1).clamp(0, 2),
          child: KeyedSubtree(
            key: _top,
            child: met != null
                ? MeetingHero(
                    meeting: met,
                    partner: widget.partner,
                    onTap: count > 1 ? _spread : null,
                  )
                : MemoryHero(
                    day: best!.day,
                    partner: widget.partner,
                    onTap: count > 1
                        ? _spread
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DayPage(
                                day: best.day,
                                partner: widget.partner,
                              ),
                            ),
                          ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _none(bool waiting, bool failed) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: SectionTitle('Memories'),
      ),
      if (waiting && !failed)
        const SizedBox(
          height: 150,
          child: TableLoading(label: 'Loading your memories'),
        )
      else
        PlayCard(
          padding: EdgeInsets.zero,
          child: StockRow(
            icon: failed ? AppIcons.undo : AppIcons.question,
            label: failed
                ? 'Your memories didn’t load'
                : 'Make your first memory',
            detail: failed
                ? 'Tap to try again'
                : 'Both answer today’s question and it’s kept here',
            last: true,
            onTap: failed
                ? () => ref.invalidate(deckProvider)
                : () => context.push(AppRoutes.question),
          ),
        ),
    ],
  );
}

/// Cards lying under the top one, each turned a little its own way.
class _Pile extends StatelessWidget {
  const _Pile({required this.under, required this.child});

  /// How many edges peek out: none, one or two.
  final int under;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: under * 11.0),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = under; i > 0; i--)
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(0, i * 10),
              child: Transform.rotate(
                angle: i.isOdd ? 0.022 : -0.028,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: i.isOdd ? AppColors.mint : AppColors.morning,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadow,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        child,
      ],
    ),
  );
}
