import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radii.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/clock_text.dart';
import '../../core/utils/names.dart';
import '../../core/widgets/card_sheet.dart';
import '../../core/widgets/deck_button.dart';
import '../../core/widgets/play_card.dart';
import '../../core/widgets/stock_row.dart';
import '../../core/widgets/table_page.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../people/data/people.dart';
import '../today/presentation/providers/today_signal.dart';
import 'special_date.dart';
import 'special_date_repository.dart';

IconData dateIcon(DateKind kind) => switch (kind) {
  DateKind.birthday => AppIcons.cake,
  DateKind.anniversary => AppIcons.love,
  DateKind.other => AppIcons.star,
};

/// Birthdays, their anniversary, and whatever else comes back every year.
class DatesScreen extends ConsumerWidget {
  const DatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(specialDatesProvider);
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final now = ref.watch(nowProvider);
    final found = value.value;
    if (found == null) {
      return TablePage(
        title: 'Special dates',
        child: value.isLoading
            ? const TableLoading(label: 'Loading your dates')
            : TableMessage.failed(
                title: 'Your dates didn’t load',
                onRetry: () => ref.invalidate(specialDatesProvider),
              ),
      );
    }
    final dates = byNext(found, now);
    void add() => showCardSheet<void>(
      context: context,
      title: 'Add a date',
      body: 'It comes back every year, for both of you.',
      pinned: true,
      builder: (_) => _DateForm(have: found, partner: partner),
    );
    return TablePage(
      title: 'Special dates',
      footer: DeckButton(label: 'Add a date', onPressed: add),
      child: dates.isEmpty
          ? const TableMessage(
              title: 'No dates yet',
              body: 'Add your birthdays and your anniversary. On the day, '
                  'you both dress up on Home.',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Next(
                  date: dates.first,
                  partner: partner,
                  now: now,
                  onTap: () => _change(context, ref, dates.first, partner),
                ),
                if (dates.length > 1) ...[
                  const SizedBox(height: 14),
                  PlayCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final date in dates.skip(1))
                          StockRow(
                            icon: dateIcon(date.kind),
                            label: date.name(partner),
                            detail:
                                '${date.detail(now)}, '
                                '${daysText(date.daysLeft(now))}',
                            last: identical(date, dates.last),
                            onTap: () => _change(context, ref, date, partner),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    SpecialDate date,
    String partner,
  ) async {
    final move = await showCardSheet<bool>(
      context: context,
      title: date.name(partner),
      body: dayText(date.next(ref.read(nowProvider))),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeckButton(
            label: 'Change the day',
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 10),
          DeckButton(
            label: 'Remove for both of us',
            kind: DeckButtonKind.danger,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    );
    if (move == null || !context.mounted) return;
    DateTime? day;
    if (move) {
      day = await pickSpecialDay(context, date.kind, date.day);
      if (day == null) return;
    }
    try {
      final dates = ref.read(specialDateRepositoryProvider);
      await (day == null ? dates.remove(date.id) : dates.move(date.id, day));
      unawaited(tellPartner(ref));
      ref.invalidate(specialDatesProvider);
    } catch (e) {
      debugPrint('date not changed: $e');
      if (context.mounted) {
        notify(context, 'Not changed. Check your connection and try again.');
      }
    }
  }
}

Future<DateTime?> pickSpecialDay(
  BuildContext context,
  DateKind kind,
  DateTime? from,
) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate:
        from ??
        (kind == DateKind.birthday ? DateTime(now.year - 22, 1, 1) : now),
    firstDate: DateTime(1930),
    // An anniversary has happened. Anything else may still be ahead.
    lastDate: kind == DateKind.other ? DateTime(now.year + 5, 12, 31) : now,
    initialDatePickerMode: from == null && kind != DateKind.other
        ? DatePickerMode.year
        : DatePickerMode.day,
    helpText: switch (kind) {
      DateKind.birthday => 'Day of birth',
      DateKind.anniversary => 'The day it started',
      DateKind.other => 'The first time',
    },
    confirmText: 'Use this day',
  );
}

/// The nearest one, large.
class _Next extends StatelessWidget {
  const _Next({
    required this.date,
    required this.partner,
    required this.now,
    required this.onTap,
  });

  final SpecialDate date;
  final String partner;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final left = date.daysLeft(now);
    return Semantics(
      button: true,
      label:
          '${date.name(partner)}, ${daysText(left)}, ${date.detail(now)}',
      excludeSemantics: true,
      onTap: onTap,
      child: PlayCard(
        color: left == 0
            ? AppColors.sun
            : left <= 14
            ? AppColors.dawn
            : AppColors.stock,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(date.name(partner), style: text.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    left < 2
                        ? '${daysText(left)[0].toUpperCase()}'
                              '${daysText(left).substring(1)}!'
                        : '$left days',
                    style: text.displaySmall?.copyWith(color: AppColors.red),
                  ),
                  Text(date.detail(now), style: text.bodyLarge),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(dateIcon(date.kind), size: 64, color: AppColors.ink),
          ],
        ),
      ),
    );
  }
}

class _DateForm extends ConsumerStatefulWidget {
  const _DateForm({required this.have, required this.partner});

  final List<SpecialDate> have;
  final String partner;

  @override
  ConsumerState<_DateForm> createState() => _DateFormState();
}

typedef _What = ({DateKind kind, bool mine, String label});

class _DateFormState extends ConsumerState<_DateForm> {
  final _title = TextEditingController();
  late final List<_What> _choices = [
    // Each birthday once.
    for (final mine in const [false, true])
      if (!widget.have.any(
        (d) => d.kind == DateKind.birthday && d.mine == mine,
      ))
        (
          kind: DateKind.birthday,
          mine: mine,
          label: mine ? 'Your birthday' : '${widget.partner}’s birthday',
        ),
    if (!widget.have.any((d) => d.kind == DateKind.anniversary))
      (kind: DateKind.anniversary, mine: false, label: 'Your anniversary'),
    (kind: DateKind.other, mine: false, label: 'Something else'),
  ];
  late _What _what = _choices.first;
  DateTime? _day;
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    final day = await pickSpecialDay(context, _what.kind, _day);
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final id = await ref.read(activeCoupleIdProvider.future);
      final people = await ref.read(peopleProvider.future);
      if (id == null || !mounted) return;
      await ref.read(specialDateRepositoryProvider).add(
        id,
        kind: _what.kind,
        day: _day!,
        personId: _what.kind != DateKind.birthday
            ? null
            : (_what.mine ? people.me : people.partner)?.id,
        title: _what.kind == DateKind.other ? _title.text.trim() : null,
      );
      unawaited(HapticFeedback.lightImpact());
      unawaited(tellPartner(ref));
      ref.invalidate(specialDatesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('date not saved: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Saving needs it, so it must be here before anyone taps.
    ref.watch(activeCoupleIdProvider);
    final other = _what.kind == DateKind.other;
    final day = _day;
    final ready = day != null && (!other || _title.text.trim().isNotEmpty);
    return SheetForm(
      footer: DeckButton(
        label: 'Save date',
        busy: _busy,
        onPressed: ready ? _save : null,
      ),
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final what in _choices)
                Semantics(
                  button: true,
                  selected: what == _what,
                  child: Material(
                    color: what == _what ? AppColors.sun : Colors.white,
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: what == _what
                            ? AppColors.ink
                            : AppColors.stockShade,
                        width: 2.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _what = what),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(dateIcon(what.kind), size: 20),
                              const SizedBox(width: 8),
                              Text(what.label, style: text.labelLarge),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (other) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              maxLength: 40,
              buildCounter: quietCounter,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'What is it?',
                hintText: 'Our first call',
              ),
            ),
          ],
          const SizedBox(height: 14),
          Material(
            color: AppColors.stockShade,
            borderRadius: BorderRadius.circular(AppRadii.field),
            clipBehavior: Clip.antiAlias,
            child: StockRow(
              icon: AppIcons.dates,
              label: day == null ? 'Pick the day' : dayText(day),
              last: true,
              onTap: _pick,
            ),
          ),
          if (_what.kind == DateKind.birthday) ...[
            const SizedBox(height: 8),
            Text(
              'Nobody’s age is shown.',
              style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
            ),
          ],
          if (_failed) ...[
            const SizedBox(height: 10),
            Text(
              'Not saved. Check your connection and try again.',
              style: text.labelMedium?.copyWith(color: AppColors.red),
            ),
          ],
        ],
      ),
    );
  }
}
