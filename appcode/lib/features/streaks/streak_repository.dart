import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/iso_date.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../home/home_memory.dart';
import '../meetings/meeting.dart';
import '../meetings/meeting_repository.dart';
import '../visit/data/visit_repository.dart';
import 'streak.dart';

/// The past days on which both of them did each thing.
typedef BothDays = ({Set<String> question, Set<String> photo, Set<String> outfit});

/// A row longer than this is shown as this many days.
const _farthest = 400;

/// Reads only dates, never answers or photos. The other person's row is
/// readable on every day you did yours, which is all a row of days needs.
final daysBothDidProvider = FutureProvider.autoDispose<BothDays>((ref) async {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return (question: <String>{}, photo: <String>{}, outfit: <String>{});
  final today = ref.watch(sharedDayProvider);
  final client = ref.watch(supabaseClientProvider);
  final from = isoDate(DateTime.parse('${today}T00:00:00Z')
      .subtract(const Duration(days: _farthest)));
  final (questions, photos, outfits) = await (
    client
        .from('daily_connections')
        .select('date, daily_answers(user_id)')
        .eq('couple_id', id)
        .gte('date', from)
        .lt('date', today)
        .neq('daily_answers.answer', ''),
    client
        .from('daily_photos')
        .select('date, user_id')
        .eq('couple_id', id)
        .gte('date', from)
        .lt('date', today),
    client
        .from('daily_outfits')
        .select('date, user_id')
        .eq('couple_id', id)
        .gte('date', from)
        .lt('date', today),
  ).wait;
  return (
    question: datesWithBoth([
      for (final day in questions)
        for (final answer in day['daily_answers'] as List? ?? const [])
          {'date': day['date'], 'user_id': (answer as Map)['user_id']},
    ]),
    photo: datesWithBoth(photos),
    outfit: datesWithBoth(outfits),
  );
});

/// As last seen today until the server answers. Null when neither is known.
final streaksProvider = Provider.autoDispose<Streaks?>((ref) {
  final days = ref.watch(daysBothDidProvider).value;
  if (days == null) return ref.watch(rememberedProvider)?.streaks;
  final today = ref.watch(sharedDayProvider);
  final plan = ref.watch(knownVisitPlanProvider);
  final together = {
    for (final met in ref.watch(meetingsProvider).value ?? const <Meeting>[])
      ...daysBetween(met.metOn, met.lastDay),
    if (plan != null)
      ...daysBetween(plan.day, lastDayOf(plan.day, plan.askAfter)),
  };
  int row(Set<String> done) => daysInARow(done, today, together: together);
  return Streaks(
    question: row(days.question),
    photo: row(days.photo),
    outfit: row(days.outfit),
  );
});
