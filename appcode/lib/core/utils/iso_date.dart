String isoDate([DateTime? date]) =>
    (date ?? DateTime.now()).toIso8601String().split('T').first;

/// The day both partners share, whatever their time zones.
///
/// The database deals a new question at midnight UTC, so photos and outfits
/// use the same boundary. Local dates would put partners on different days.
String sharedDay({int offset = 0, DateTime? now}) => isoDate(
    (now ?? DateTime.now()).toUtc().add(Duration(days: offset)));

/// When the next set of daily cards starts, in this phone's time.
DateTime nextSharedDay([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day + 1).toLocal();
}
