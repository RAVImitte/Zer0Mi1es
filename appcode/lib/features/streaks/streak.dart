import 'package:flutter/foundation.dart';

import '../../core/utils/iso_date.dart';
import '../today/presentation/providers/ritual_providers.dart' show PairState;

/// Days in a row both of them did it, up to and including yesterday. Today is
/// known live, so it is added where the number is shown.
@immutable
class Streaks {
  const Streaks({this.question = 0, this.photo = 0, this.outfit = 0});

  final int question;
  final int photo;
  final int outfit;

  Map<String, dynamic> toJson() =>
      {'question': question, 'photo': photo, 'outfit': outfit};

  static Streaks? fromJson(Object? raw) => raw is! Map
      ? null
      : Streaks(
          question: (raw['question'] as num?)?.toInt() ?? 0,
          photo: (raw['photo'] as num?)?.toInt() ?? 0,
          outfit: (raw['outfit'] as num?)?.toInt() ?? 0,
        );
}

/// What a bubble says: how many days, and whether today already counts.
typedef Streak = ({int days, bool today});

/// Null when there is nothing to count. A row that ended simply isn't there.
Streak? streakNow(int before, PairState? today) => switch (today) {
      PairState.both => (days: before + 1, today: true),
      _ => before > 0 ? (days: before, today: false) : null,
    };

/// Counts back from the day before [today]. A day in [together] never breaks
/// the row: being with each other must not cost anything.
int daysInARow(
  Set<String> done,
  String today, {
  Set<String> together = const {},
}) {
  if (done.isEmpty) return 0;
  final start = DateTime.parse('${today}T00:00:00Z');
  final first = done.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
  var count = 0;
  for (var back = 1;; back++) {
    final day = isoDate(start.subtract(Duration(days: back)));
    if (day.compareTo(first) < 0) return count;
    if (done.contains(day)) {
      count++;
    } else if (!together.contains(day)) {
      return count;
    }
  }
}

/// Every day from [from] to [to], both included.
Iterable<String> daysBetween(DateTime from, DateTime to) sync* {
  final last = DateTime.utc(to.year, to.month, to.day);
  for (var day = DateTime.utc(from.year, from.month, from.day);
      !day.isAfter(last);
      day = day.add(const Duration(days: 1))) {
    yield isoDate(day);
  }
}

/// The dates on which two different people each have a row.
Set<String> datesWithBoth(Iterable<Map<String, dynamic>> rows) {
  final people = <String, Set<Object?>>{};
  for (final row in rows) {
    (people['${row['date']}'] ??= {}).add(row['user_id']);
  }
  return {
    for (final MapEntry(:key, :value) in people.entries)
      if (value.length > 1) key,
  };
}
