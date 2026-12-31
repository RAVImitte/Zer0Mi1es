import 'package:flutter/foundation.dart';

import '../../core/utils/clock_text.dart';
import '../matches/match.dart';

enum DateKind { birthday, anniversary, other }

/// A day that comes back every year.
@immutable
class SpecialDate {
  const SpecialDate({
    required this.id,
    required this.kind,
    required this.day,
    this.mine = false,
    this.title,
  });

  final String id;
  final DateKind kind;

  /// The first time it happened.
  final DateTime day;

  /// A birthday that is yours, not your partner's.
  final bool mine;

  /// Only for [DateKind.other].
  final String? title;

  factory SpecialDate.fromRow(Map<String, dynamic> row, String? uid) =>
      SpecialDate(
        id: row['id'] as String,
        kind: DateKind.values.asNameMap()[row['kind']] ?? DateKind.other,
        day: DateTime.parse(row['day'] as String),
        mine: row['person_id'] != null && row['person_id'] == uid,
        title: row['title'] as String?,
      );

  /// Today or later. The 29th of February becomes the 28th in other years.
  DateTime next(DateTime now) {
    DateTime on(int year) {
      final last = DateTime(year, day.month + 1, 0).day;
      return DateTime(year, day.month, day.day > last ? last : day.day);
    }

    final today = DateTime(now.year, now.month, now.day);
    final thisYear = on(now.year);
    return thisYear.isBefore(today) ? on(now.year + 1) : thisYear;
  }

  int daysLeft(DateTime now) {
    final at = next(now);
    return DateTime.utc(at.year, at.month, at.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
  }

  /// How many years it will be, the next time.
  int years(DateTime now) => next(now).year - day.year;

  String name(String partner) => switch (kind) {
    DateKind.birthday => mine ? 'Your birthday' : '$partner’s birthday',
    DateKind.anniversary => 'Your anniversary',
    DateKind.other => title ?? 'A special day',
  };

  /// "14 Mar", and how many years for anything but a birthday.
  String detail(DateTime now) {
    final count = years(now);
    final years_ = switch (count) {
      < 1 => null,
      1 => '1 year',
      _ => '$count years',
    };
    return [
      dayText(next(now), now: now),
      if (kind != DateKind.birthday) ?years_,
    ].join(', ');
  }
}

/// "in 12 days".
String daysText(int left) => switch (left) {
  0 => 'today',
  1 => 'tomorrow',
  _ => 'in $left days',
};

/// The nearest first.
List<SpecialDate> byNext(Iterable<SpecialDate> dates, DateTime now) =>
    [...dates]..sort((a, b) {
      final gap = a.daysLeft(now).compareTo(b.daysLeft(now));
      return gap != 0 ? gap : a.kind.index.compareTo(b.kind.index);
    });

/// What Home says about it. Only the day itself and the day before count, so
/// the rest of the year Home stays as it is.
String? headerFor(SpecialDate? date, String partner, DateTime now) {
  if (date == null) return null;
  final left = date.daysLeft(now);
  if (left > 1) return null;
  if (left == 1) {
    final name = date.name(partner);
    return '$name is tomorrow';
  }
  final years = date.years(now);
  return switch (date.kind) {
    DateKind.birthday =>
      date.mine ? 'Happy birthday!' : 'It’s $partner’s birthday!',
    DateKind.anniversary when years == 1 => '1 year together today',
    DateKind.anniversary when years > 1 => '$years years together today',
    DateKind.anniversary => 'Happy anniversary!',
    DateKind.other => 'Today: ${date.name(partner)}',
  };
}

/// Confetti for the day, played once and again from the sticker on Home.
Match partyFor(SpecialDate date, String partner, DateTime now) => Match(
  'date:${date.id}',
  switch (date.kind) {
    DateKind.birthday =>
      date.mine ? 'Happy birthday!' : 'Happy birthday, $partner!',
    DateKind.anniversary => 'Happy anniversary!',
    DateKind.other => '${date.name(partner)}!',
  },
  switch (date.kind) {
    DateKind.birthday =>
      date.mine ? '$partner brought balloons.' : 'Be the first to say it.',
    DateKind.anniversary when date.years(now) > 1 =>
      '${date.years(now)} years of you two.',
    DateKind.anniversary => 'Here’s to you two.',
    DateKind.other => 'You both dressed up for it.',
  },
  party: true,
);
