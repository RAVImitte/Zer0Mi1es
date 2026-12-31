import 'package:flutter/foundation.dart';

import 'kept_day.dart';

/// The one day worth showing large, and why.
@immutable
class Highlight {
  const Highlight(this.day, this.why);

  final KeptDay day;
  final String why;
}

/// The same date in an earlier year wins, then the same date in an earlier
/// month, then the newest day with photos, then simply the newest day.
Highlight? highlightOf(List<KeptDay> days, DateTime now) {
  if (days.isEmpty) return null;
  int monthsAgo(DateTime d) => (now.year - d.year) * 12 + now.month - d.month;
  KeptDay? oldest;
  var most = 0;
  for (final day in days) {
    final ago = monthsAgo(day.date);
    if (day.date.day != now.day || ago < 1) continue;
    // A whole year means more than eleven or thirteen months.
    final weight = ago % 12 == 0 ? ago * 1000 : ago;
    if (weight > most) {
      most = weight;
      oldest = day;
    }
  }
  if (oldest != null) {
    final ago = monthsAgo(oldest.date);
    final (count, unit) = ago % 12 == 0 ? (ago ~/ 12, 'year') : (ago, 'month');
    return Highlight(
      oldest,
      count == 1 ? 'One $unit ago today' : '$count ${unit}s ago today',
    );
  }
  final newest = days.reduce((a, b) => b.date.isAfter(a.date) ? b : a);
  KeptDay? pictured;
  for (final day in days.where((d) => d.hasPhotos)) {
    if (pictured == null || day.date.isAfter(pictured.date)) pictured = day;
  }
  return pictured == null
      ? Highlight(newest, 'Your latest day')
      : Highlight(pictured, 'Your latest photos');
}
