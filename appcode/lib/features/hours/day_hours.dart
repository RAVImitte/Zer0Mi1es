import 'package:flutter/foundation.dart';

import '../../core/utils/clock_text.dart';

/// When someone is usually up, and when work or class keeps them busy.
/// Everything is minutes after midnight, in their own time.
@immutable
class DayHours {
  const DayHours({
    this.wake = 8 * 60,
    this.sleep = 23 * 60,
    this.busyFrom,
    this.busyTo,
  });

  final int wake;
  final int sleep;

  /// Monday to Friday. Both null when nothing keeps them busy.
  final int? busyFrom;
  final int? busyTo;

  static bool _within(int minute, int from, int to) =>
      from < to ? minute >= from && minute < to : minute >= from || minute < to;

  bool awakeAt(DateTime time) =>
      wake == sleep || _within(time.hour * 60 + time.minute, wake, sleep);

  bool busyAt(DateTime time) {
    final from = busyFrom, to = busyTo;
    return from != null &&
        to != null &&
        from != to &&
        time.weekday <= DateTime.friday &&
        _within(time.hour * 60 + time.minute, from, to);
  }

  bool freeAt(DateTime time) => awakeAt(time) && !busyAt(time);

  DayHours withBusy(int? from, int? to) =>
      DayHours(wake: wake, sleep: sleep, busyFrom: from, busyTo: to);

  DayHours withDay({int? wake, int? sleep}) => DayHours(
    wake: wake ?? this.wake,
    sleep: sleep ?? this.sleep,
    busyFrom: busyFrom,
    busyTo: busyTo,
  );

  Map<String, int> toJson() => {
    'wake': wake,
    'sleep': sleep,
    'busy_from': ?busyFrom,
    'busy_to': ?busyTo,
  };

  static DayHours? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int? minute(String key) {
      final value = raw[key];
      return value is int && value >= 0 && value < 24 * 60 ? value : null;
    }

    const usual = DayHours();
    final from = minute('busy_from'), to = minute('busy_to');
    final busy = from != null && to != null;
    return DayHours(
      wake: minute('wake') ?? usual.wake,
      sleep: minute('sleep') ?? usual.sleep,
      busyFrom: busy ? from : null,
      busyTo: busy ? to : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DayHours &&
      wake == other.wake &&
      sleep == other.sleep &&
      busyFrom == other.busyFrom &&
      busyTo == other.busyTo;

  @override
  int get hashCode => Object.hash(wake, sleep, busyFrom, busyTo);
}

/// A stretch when both of them could talk.
@immutable
class Overlap {
  const Overlap({
    required this.from,
    required this.to,
    required this.theirFrom,
    required this.theirTo,
    required this.now,
    this.free = false,
  });

  final DateTime from;
  final DateTime to;

  /// The same moments on the partner's clock.
  final DateTime theirFrom;
  final DateTime theirTo;

  /// It has already started.
  final bool now;

  /// Both said when they are busy or asleep, so this is more than a guess.
  final bool free;

  String get word => free ? 'free' : 'awake';
}

const _step = Duration(minutes: 15);
const _atLeast = Duration(minutes: 30);

/// The next time both can talk, within a day and a half. Null when their days
/// never meet.
Overlap? nextOverlap({
  required DateTime now,
  required DateTime Function(DateTime mine) theirTime,
  DayHours? mine,
  DayHours? theirs,
}) {
  final my = mine ?? const DayHours(), their = theirs ?? const DayHours();
  final start = now.subtract(
    Duration(
      minutes: now.minute % _step.inMinutes,
      seconds: now.second,
      milliseconds: now.millisecond,
      microseconds: now.microsecond,
    ),
  );
  DateTime? from;
  Overlap? close(DateTime to) {
    final begin = from!;
    from = null;
    final left = to.difference(begin.isBefore(now) ? now : begin);
    if (left < _atLeast) return null;
    return Overlap(
      from: begin,
      to: to,
      theirFrom: theirTime(begin),
      theirTo: theirTime(to),
      now: !begin.isAfter(now),
      free: mine != null && theirs != null,
    );
  }

  const steps = 36 * 4;
  for (var i = 0; i <= steps; i++) {
    final at = start.add(_step * i);
    final both = i < steps && my.freeAt(at) && their.freeAt(theirTime(at));
    if (both) {
      from ??= at;
    } else if (from != null) {
      final found = close(at);
      if (found != null) return found;
    }
  }
  return null;
}

/// "8 pm" or "8:30 pm".
String hourText(DateTime time) => clockText(time).replaceFirst(':00', '');

/// "8 to 10 pm", or "11 am to 1 pm" when it crosses noon or midnight.
String spanText(DateTime from, DateTime to) {
  final first = hourText(from), last = hourText(to);
  final sameHalf = (from.hour < 12) == (to.hour < 12);
  return '${sameHalf ? first.split(' ').first : first} to $last';
}

/// "Tonight, 8 to 10 pm".
String whenText(Overlap overlap, DateTime now) {
  if (overlap.now) return 'Now, until ${hourText(overlap.to)}';
  final day = DateTime(now.year, now.month, now.day);
  final from = overlap.from;
  final days = DateTime(
    from.year,
    from.month,
    from.day,
  ).difference(day).inHours;
  final name = switch ((days / 24).round()) {
    0 => from.hour >= 17 ? 'Tonight' : 'Today',
    1 => 'Tomorrow',
    _ => 'In 2 days',
  };
  return '$name, ${spanText(from, overlap.to)}';
}

/// "8:00 am", from minutes after midnight.
String minuteText(int minute) =>
    clockText(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));
