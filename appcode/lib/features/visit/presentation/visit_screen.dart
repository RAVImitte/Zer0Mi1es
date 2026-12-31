import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/card_sheet.dart';
import '../../../core/widgets/deck_button.dart';
import '../../../core/widgets/table_page.dart';
import '../../meetings/meeting.dart';
import '../../meetings/meeting_form.dart';
import '../../meetings/meeting_repository.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../today/presentation/providers/today_signal.dart';
import '../data/visit_repository.dart';
import 'countdown_card.dart';

/// The day they meet next, and the two of them on their way to it.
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

  Future<void> _keep(DateTime visit, DateTime lastDay) async {
    final saved =
        await showMeetingForm(context, metOn: visit, lastDay: lastDay);
    if (saved && mounted) {
      notify(context, 'Saved to your memories. When do you meet next?');
    }
  }

  Future<void> _missed() async {
    final again = await showCardSheet<bool>(
      context: context,
      title: 'Next time, then',
      body: 'Pick a new day, or leave it open for now.',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeckButton(
            label: 'Pick a new day',
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 10),
          DeckButton(
            label: 'Leave it open',
            kind: DeckButtonKind.onStock,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    );
    if (again == null || !mounted) return;
    again ? await _pick(null) : await _change((repo, id) => repo.clear(id));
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
    setState(() => _busy = true);
    try {
      final id = await ref.read(activeCoupleIdProvider.future);
      if (id == null || !mounted) return;
      await run(ref.read(visitRepositoryProvider), id);
      unawaited(tellPartner(ref));
      ref.invalidate(visitPlanProvider);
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
    // Saving needs it, so it must be here before anyone taps.
    ref.watch(activeCoupleIdProvider);
    final value = ref.watch(visitPlanProvider);
    if (!value.hasValue) {
      return TablePage(
        title: 'Next visit',
        child: value.hasError
            ? TableMessage.failed(
                title: 'Your visit didn’t load',
                onRetry: () => ref.invalidate(visitPlanProvider),
              )
            : const TableLoading(label: 'Loading your visit'),
      );
    }
    final plan = value.value;
    final visit = plan?.day;
    final now = ref.watch(nowProvider);
    final stage = ref.watch(visitStageProvider);
    if (stage == VisitStage.ask || stage == VisitStage.together) {
      final asking = stage == VisitStage.ask;
      return TablePage(
        title: asking ? 'Your visit' : 'Together',
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DeckButton(
              label: 'Add your favourite photo',
              busy: _busy,
              kind: asking ? DeckButtonKind.main : DeckButtonKind.onTable,
              onPressed: () => _keep(
                visit!,
                asking ? lastDayOf(visit, plan!.askAfter) : now,
              ),
            ),
            if (asking) ...[
              const SizedBox(height: 10),
              DeckButton(
                label: 'Still together, ask tomorrow',
                kind: DeckButtonKind.onTable,
                onPressed: _busy
                    ? null
                    : () => _change(
                        (repo, id) => repo.askLater(
                          id,
                          DateTime(now.year, now.month, now.day + 1),
                        ),
                      ),
              ),
              DeckLink(
                label: 'We didn’t meet',
                onPressed: _busy ? null : _missed,
              ),
            ],
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Scene(),
            const SizedBox(height: 18),
            Text(
              asking
                  ? 'Keep one favourite each, and this visit stays in your '
                        'memories.'
                  : 'Enjoy it. We’ll ask how it was tomorrow.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: AppColors.onTableSoft),
            ),
          ],
        ),
      );
    }
    final left = visit == null ? null : daysUntil(visit, now);
    if (visit == null || left! < 0) {
      return TablePage(
        title: 'Next visit',
        footer: DeckButton(
          label: 'Pick the day',
          busy: _busy,
          onPressed: () => _pick(null),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Scene(),
            const SizedBox(height: 18),
            Text(
              'Pick the day, and every day you’ll both stand a little closer.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(color: AppColors.onTableSoft),
            ),
          ],
        ),
      );
    }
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
      child: const _Scene(),
    );
  }
}

/// The countdown as large as the page allows, in the same shape everywhere.
class _Scene extends StatelessWidget {
  const _Scene();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => CountdownCard(height: box.maxWidth * 0.86),
  );
}
