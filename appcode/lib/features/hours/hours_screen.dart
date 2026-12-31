import 'dart:async';

import 'package:flutter/material.dart';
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
import '../figure/presentation/figure_painter.dart' show heartPath;
import '../people/data/people.dart';
import '../today/presentation/providers/today_signal.dart';
import 'day_hours.dart';
import 'hours_providers.dart';
import 'request_talk.dart';

/// When the two of them can talk, on one strip each.
class HoursScreen extends ConsumerStatefulWidget {
  const HoursScreen({super.key});

  @override
  ConsumerState<HoursScreen> createState() => _HoursScreenState();
}

class _HoursScreenState extends ConsumerState<HoursScreen> {
  @override
  void initState() {
    super.initState();
    // The partner may have changed theirs since the app opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(peopleProvider);
    });
  }

  Future<void> _save(DayHours hours) async {
    try {
      await ref.read(peopleRepositoryProvider).saveHours(hours);
      unawaited(tellPartner(ref));
      ref.invalidate(peopleProvider);
    } catch (e) {
      debugPrint('hours not saved: $e');
      if (mounted) {
        notify(context, 'Not saved. Check your connection and try again.');
      }
    }
  }

  Future<int?> _time(String title, int from) async {
    final picked = await showTimePicker(
      context: context,
      helpText: title,
      initialTime: TimeOfDay(hour: from ~/ 60, minute: from % 60),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  Future<void> _busy(DayHours hours) async {
    if (hours.busyFrom != null) {
      final change = await showCardSheet<bool>(
        context: context,
        title: 'Busy on weekdays',
        body: '${minuteText(hours.busyFrom!)} to ${minuteText(hours.busyTo!)}',
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DeckButton(
              label: 'Change the times',
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 10),
            DeckButton(
              label: 'I’m not busy',
              kind: DeckButtonKind.onStock,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      );
      if (change == null || !mounted) return;
      if (!change) return _save(hours.withBusy(null, null));
    }
    final from = await _time('Busy from', hours.busyFrom ?? 9 * 60);
    if (from == null || !mounted) return;
    final to = await _time('Busy until', hours.busyTo ?? 17 * 60);
    if (to == null) return;
    await _save(hours.withBusy(from, to));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partner = firstName(ref.watch(partnerNameProvider).value);
    final now = ref.watch(nowProvider);
    final people = ref.watch(peopleProvider).value;
    final zone = people?.partner?.timezone;
    final overlap = ref.watch(overlapProvider);
    final mine = ref.watch(myHoursProvider);
    final theirs = ref.watch(partnerHoursProvider);
    final hours = mine ?? const DayHours();
    final known = timeIn(zone, now) != null;
    final sameClock =
        overlap != null && overlap.from.hour == overlap.theirFrom.hour &&
        overlap.from.minute == overlap.theirFrom.minute;
    return TablePage(
      title: 'When to talk',
      footer: DeckButton(
        label: 'Ask $partner to talk',
        onPressed: () => requestTalk(context, ref, partner, fromHours: true),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayCard(
            color: overlap?.now ?? false ? AppColors.mint : AppColors.stock,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  overlap == null
                      ? known
                            ? 'Your days don’t meet yet'
                            : 'No time zone for $partner yet'
                      : 'You’re both ${overlap.word}',
                  style: text.labelLarge?.copyWith(color: AppColors.inkSoft),
                ),
                const SizedBox(height: 2),
                Text(
                  overlap == null
                      ? known
                            ? 'Try shorter busy hours'
                            : 'It fills in once $partner opens the app'
                      : whenText(overlap, now),
                  style: text.headlineMedium,
                ),
                if (overlap != null && !sameClock) ...[
                  const SizedBox(height: 2),
                  Text(
                    'That’s ${overlap.now ? 'until '
                              '${hourText(overlap.theirTo)}' : spanText(overlap.theirFrom, overlap.theirTo)}'
                    ' for $partner',
                    style: text.bodyLarge,
                  ),
                ],
                if (known) ...[
                  const SizedBox(height: 16),
                  ExcludeSemantics(
                    child: SizedBox(
                      height: 128,
                      child: CustomPaint(
                        painter: _DayStrips(
                          now: now,
                          mine: hours,
                          theirs: theirs ?? const DayHours(),
                          theirTime: (at) => timeIn(zone, at)!,
                          overlap: overlap,
                          names: ('You', partner),
                          style: text.labelSmall!,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      for (final (label, color) in [
                        (
                          mine != null && theirs != null ? 'Free' : 'Awake',
                          AppColors.mint,
                        ),
                        if (hours.busyFrom != null || theirs?.busyFrom != null)
                          ('Busy', AppColors.peach),
                        ('Asleep', AppColors.night),
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.ink,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(label, style: text.labelSmall),
                          ],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (known && theirs == null) ...[
            const SizedBox(height: 10),
            Text(
              '$partner hasn’t set any hours, so this counts on '
              '8\u00A0am to 11\u00A0pm.',
              style: text.bodyMedium?.copyWith(color: AppColors.onTableSoft),
            ),
          ],
          if (people?.keepsHours ?? false) ...[
            const SizedBox(height: 16),
            PlayCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  StockRow(
                    icon: AppIcons.wake,
                    label: 'You wake up',
                    detail: minuteText(hours.wake),
                    onTap: () async {
                      final at = await _time('You wake up', hours.wake);
                      if (at != null) await _save(hours.withDay(wake: at));
                    },
                  ),
                  StockRow(
                    icon: AppIcons.sleep,
                    label: 'You go to sleep',
                    detail: minuteText(hours.sleep),
                    onTap: () async {
                      final at = await _time('You go to sleep', hours.sleep);
                      if (at != null) await _save(hours.withDay(sleep: at));
                    },
                  ),
                  StockRow(
                    icon: AppIcons.clock,
                    label: 'Busy on weekdays',
                    detail: hours.busyFrom == null
                        ? 'Work or class, if you have any'
                        : '${minuteText(hours.busyFrom!)} to '
                              '${minuteText(hours.busyTo!)}',
                    last: true,
                    onTap: () => _busy(hours),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The next 24 hours for both, starting now on the left.
class _DayStrips extends CustomPainter {
  const _DayStrips({
    required this.now,
    required this.mine,
    required this.theirs,
    required this.theirTime,
    required this.overlap,
    required this.names,
    required this.style,
  });

  final DateTime now;
  final DayHours mine;
  final DayHours theirs;
  final DateTime Function(DateTime mine) theirTime;
  final Overlap? overlap;
  final (String, String) names;
  final TextStyle style;

  static const _tall = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    const steps = 96;
    final w = size.width / steps;
    final line = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    void words(String text, Offset at, {bool center = false}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final x = center
          ? (at.dx - painter.width / 2).clamp(0.0, size.width - painter.width)
          : at.dx;
      painter
        ..paint(canvas, Offset(x, at.dy))
        ..dispose();
    }

    void row(String name, double top, DayHours hours, bool their) {
      words(name, Offset(2, top));
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top + 17, size.width, _tall),
        const Radius.circular(AppRadii.field * 0.6),
      );
      canvas
        ..save()
        ..clipRRect(bar);
      for (var i = 0; i < steps; i++) {
        final at = now.add(Duration(minutes: 15 * i));
        final there = their ? theirTime(at) : at;
        canvas.drawRect(
          Rect.fromLTWH(i * w, top + 17, w + 0.6, _tall),
          Paint()
            ..color = !hours.awakeAt(there)
                ? AppColors.night
                : hours.busyAt(there)
                ? AppColors.peach
                : AppColors.mint,
        );
      }
      canvas
        ..restore()
        ..drawRRect(bar, line);
    }

    row(names.$1, 0, mine, false);
    row(names.$2, 48, theirs, true);

    final both = overlap;
    if (both != null) {
      double x(DateTime at) =>
          (at.difference(now).inMinutes / 1440 * size.width)
              .clamp(0.0, size.width);
      final left = x(both.from), right = x(both.to);
      if (right - left > 6) {
        final frame = RRect.fromRectAndRadius(
          Rect.fromLTRB(left + 1, 13, right - 1, 95),
          const Radius.circular(9),
        );
        canvas.drawRRect(
          frame,
          Paint()
            ..color = AppColors.red
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5,
        );
        final heart = heartPath(Offset((left + right) / 2, 54.5), 9);
        canvas
          ..drawPath(heart, Paint()..color = AppColors.red)
          ..drawPath(heart, line);
      }
    }

    // Hours on your own clock.
    final first = DateTime(now.year, now.month, now.day, now.hour + 1);
    for (var i = 0; i < 24; i++) {
      final at = first.add(Duration(hours: i));
      if (at.hour % 6 != 0) continue;
      final x = at.difference(now).inMinutes / 1440 * size.width;
      if (x < 14 || x > size.width - 14) continue;
      canvas.drawLine(Offset(x, 98), Offset(x, 104), line);
      words(hourText(at), Offset(x, 107), center: true);
    }
  }

  @override
  bool shouldRepaint(_DayStrips old) =>
      old.now != now ||
      old.mine != mine ||
      old.theirs != theirs ||
      old.names != names;
}
