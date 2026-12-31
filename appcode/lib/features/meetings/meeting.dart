import 'package:flutter/foundation.dart';

import '../../core/utils/clock_text.dart';

/// What one of them keeps from a visit: a photo, a few words, or both.
@immutable
class MeetingPage {
  const MeetingPage({this.photo, this.words});

  final String? photo;
  final String? words;
}

/// One time they were in the same place.
@immutable
class Meeting {
  const Meeting({
    required this.id,
    required this.metOn,
    required this.lastDay,
    this.mine,
    this.theirs,
  });

  final String id;
  final DateTime metOn;
  final DateTime lastDay;
  final MeetingPage? mine;
  final MeetingPage? theirs;

  int get days =>
      DateTime.utc(lastDay.year, lastDay.month, lastDay.day)
          .difference(DateTime.utc(metOn.year, metOn.month, metOn.day))
          .inDays +
      1;

  /// "8 Jan", "8 to 10 Jan" or "30 Jan to 2 Feb".
  String when({DateTime? now}) {
    final last = dayText(lastDay, now: now);
    if (days == 1) return last;
    final sameMonth =
        metOn.month == lastDay.month && metOn.year == lastDay.year;
    return sameMonth
        ? '${metOn.day} to $last'
        : '${dayText(metOn, now: now)} to $last';
  }

  String get length => days == 1 ? 'One day together' : '$days days together';

  factory Meeting.fromRow(Map<String, dynamic> row, String? uid) {
    MeetingPage? mine, theirs;
    for (final page in (row['meeting_photos'] as List? ?? const [])) {
      final one = page as Map<String, dynamic>;
      final kept = MeetingPage(
        photo: one['storage_path'] as String?,
        words: one['words'] as String?,
      );
      one['user_id'] == uid ? mine = kept : theirs = kept;
    }
    return Meeting(
      id: row['id'] as String,
      metOn: DateTime.parse(row['met_on'] as String),
      lastDay: DateTime.parse(row['last_day'] as String),
      mine: mine,
      theirs: theirs,
    );
  }
}

/// Where a planned visit has got to.
enum VisitStage {
  /// Nothing planned, or everything about the last one is done.
  none,

  /// Today or later.
  planned,

  /// It has started, and they said they are still together.
  together,

  /// It is over, and you have not said how it was.
  ask,
}

/// After this long the app stops asking.
const _forget = 45;

/// [meetings] is null when they cannot be saved yet, so nothing is asked.
VisitStage visitStage({
  required DateTime? visit,
  required DateTime? askAfter,
  required List<Meeting>? meetings,
  required DateTime now,
}) {
  if (visit == null) return VisitStage.none;
  int from(DateTime day) => DateTime.utc(now.year, now.month, now.day)
      .difference(DateTime.utc(day.year, day.month, day.day))
      .inDays;
  final since = from(visit);
  if (since <= 0) return VisitStage.planned;
  if (meetings == null) return VisitStage.none;
  final kept = meetings.any((m) => m.mine != null && from(m.metOn) == since);
  if (kept) return VisitStage.none;
  final later = askAfter != null && askAfter.isAfter(visit);
  if (later && from(askAfter) < 0) return VisitStage.together;
  // Counted from the last day they were together, however long they stayed.
  return (later ? from(askAfter) : since) > _forget
      ? VisitStage.none
      : VisitStage.ask;
}

/// The last day together: the day before the app may ask.
DateTime lastDayOf(DateTime visit, DateTime? askAfter) {
  if (askAfter == null || !askAfter.isAfter(visit)) return visit;
  return DateTime(askAfter.year, askAfter.month, askAfter.day - 1);
}

/// The visit worth showing first: a new one for three weeks, then again on the
/// same date in later years.
({Meeting meeting, String why})? meetingToShow(
  List<Meeting> meetings,
  DateTime now,
) {
  for (final one in meetings) {
    final since = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(
            one.lastDay.year, one.lastDay.month, one.lastDay.day))
        .inDays;
    if (since >= 0 && since <= 21) return (meeting: one, why: 'You met!');
    final years = now.year - one.metOn.year;
    if (years > 0 && one.metOn.month == now.month && one.metOn.day == now.day) {
      return (
        meeting: one,
        why: years == 1
            ? 'You met one year ago today'
            : 'You met $years years ago today',
      );
    }
  }
  return null;
}
