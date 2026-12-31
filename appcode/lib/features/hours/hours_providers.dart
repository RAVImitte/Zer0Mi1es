import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/time/clock_provider.dart';
import '../../core/utils/clock_text.dart';
import '../people/data/people.dart';
import 'day_hours.dart';

/// Null until they said so themselves.
final myHoursProvider = Provider<DayHours?>(
  (ref) => ref.watch(knownPeopleProvider)?.me?.hours,
);

final partnerHoursProvider = Provider<DayHours?>(
  (ref) => ref.watch(knownPeopleProvider)?.partner?.hours,
);

/// When the two of them can talk next. Null when the partner's time zone is not
/// known, or their days never meet.
final overlapProvider = Provider<Overlap?>((ref) {
  final zone = ref.watch(knownPeopleProvider)?.partner?.timezone;
  final now = ref.watch(nowProvider);
  if (timeIn(zone, now) == null) return null;
  return nextOverlap(
    now: now,
    mine: ref.watch(myHoursProvider),
    theirs: ref.watch(partnerHoursProvider),
    theirTime: (mine) => timeIn(zone, mine)!,
  );
});
