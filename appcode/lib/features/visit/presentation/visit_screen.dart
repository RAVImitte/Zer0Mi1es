import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/clock_text.dart';
import '../../../core/utils/names.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/play_card.dart';
import '../../../core/widgets/table_page.dart';
import '../../canvas/presentation/card_back.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../data/visit_repository.dart';

/// A pile that loses one card a day until they meet.
class VisitScreen extends ConsumerStatefulWidget {
  const VisitScreen({super.key});

  @override
  ConsumerState<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends ConsumerState<VisitScreen> {
  bool _busy = false;

  Future<void> _pick(DateTime? current) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first =
        current != null && current.isAfter(today) ? current : today;
    final day = await showDatePicker(
      context: context,
      initialDate: first,
      firstDate: today,
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: 'The day you meet',
      confirmText: 'Save date',
    );
    if (day == null || !mounted) return;
    await _change((repo, id) => repo.save(id, day));
  }

  Future<void> _clear() async {
    final ok = await confirmOnCard(
      context: context,
      title: 'Remove this date?',
      body: 'The countdown disappears for both of you.',
      action: 'Remove date',
      cancel: 'Keep it',
      danger: true,
    );
    if (ok && mounted) await _change((repo, id) => repo.clear(id));
  }

  Future<void> _change(
      Future<void> Function(VisitRepository repo, String id) run) async {
    final id = ref.read(activeCoupleIdProvider).value;
    if (id == null) return;
    setState(() => _busy = true);
    try {
      await run(ref.read(visitRepositoryProvider), id);
      ref.invalidate(visitDateProvider);
    } catch (e) {
      debugPrint('visit failed: $e');
      if (mounted) {
        notify(context, 'Date not saved. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final value = ref.watch(visitDateProvider);
    if (!value.hasValue) {
      return TablePage(
        title: 'Next visit',
        child: value.hasError
            ? TableMessage.failed(
                title: 'Your visit didn’t load',
                onRetry: () => ref.invalidate(visitDateProvider),
              )
            : const TableLoading(label: 'Loading your visit'),
      );
    }
    final visit = value.value;
    final left =
        visit == null ? null : daysUntil(visit, ref.watch(nowProvider));
    if (visit == null || left! < 0) {
      return TablePage(
        title: 'Next visit',
        footer: DeckButton(
          label: 'Pick the day',
          busy: _busy,
          onPressed: () => _pick(null),
        ),
        child: TableMessage(
          title: 'When do you meet next?',
          body: 'Pick the day and one card leaves the pile every day until '
              'you’re with $partner.',
        ),
      );
    }
    final under = math.min(left, 9);
    return TablePage(
      title: 'Next visit',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeckButton(
            label: 'Change the day',
            kind: DeckButtonKind.onTable,
            busy: _busy,
            onPressed: () => _pick(visit),
          ),
          DeckLink(label: 'Remove date', onPressed: _busy ? null : _clear),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Center(
            child: SizedBox(
              width: 220,
              height: 220 / kCardAspect,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  for (var i = under; i > 0; i--)
                    Transform.translate(
                      offset: Offset(i * 1.6, i * 2.6),
                      child: Transform.rotate(
                        angle: math.sin(i * 2.1) * 0.045,
                        child: const CardBackFace(radius: AppRadii.card),
                      ),
                    ),
                  Transform.rotate(
                    angle: -0.03,
                    child: PlayCard(
                      child: Semantics(
                        label: visitText(visit, ref.watch(nowProvider)),
                        excludeSemantics: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.topLeft,
                                child: FittedBox(
                                  child: Text(
                                    left == 0 ? 'Today' : '$left',
                                    style: text.displaySmall?.copyWith(
                                      fontSize: 150,
                                      height: 0.95,
                                      color: AppColors.red,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              switch (left) {
                                0 => 'You meet $partner',
                                1 => 'day until $partner',
                                _ => 'days until $partner',
                              },
                              style: text.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(dayText(visit), style: text.bodyLarge),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
