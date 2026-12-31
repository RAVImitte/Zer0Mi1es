import 'package:timezone/timezone.dart' as tz;

/// "5:10 pm"
String clockText(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${time.hour < 12 ? 'am' : 'pm'}';
}

/// Local time in [iana], or null when the zone is unknown.
tz.TZDateTime? timeIn(String? iana, [DateTime? now]) {
  if (iana == null || iana.isEmpty) return null;
  try {
    return tz.TZDateTime.from(now ?? DateTime.now(), tz.getLocation(iana));
  } catch (_) {
    return null;
  }
}

/// How far [theirs] is from [mine]: "6½ hours ahead", or null when equal.
String? offsetText(Duration theirs, Duration mine) {
  final minutes = theirs.inMinutes - mine.inMinutes;
  if (minutes == 0) return null;
  final whole = minutes.abs() ~/ 60;
  final part = switch (minutes.abs() % 60) {
    0 => '',
    15 => '¼',
    30 => '½',
    45 => '¾',
    final m => ':${m.toString().padLeft(2, '0')}',
  };
  final amount = whole == 0 ? part : '$whole$part';
  final unit = whole == 1 && part.isEmpty || whole == 0 ? 'hour' : 'hours';
  return '$amount $unit ${minutes > 0 ? 'ahead' : 'behind'}';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "14 Oct" or "14 Oct 2025" when it is not this year.
String dayText(DateTime day, {DateTime? now}) {
  final base = '${day.day} ${_months[day.month - 1]}';
  return day.year == (now ?? DateTime.now()).year ? base : '$base ${day.year}';
}

/// "Oct 2026".
String monthText(DateTime day) => '${_months[day.month - 1]} ${day.year}';
