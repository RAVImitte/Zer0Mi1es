import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The kinds someone can switch off one by one in their phone's settings.
///
/// The server picks one of these by [id], in `push-notification/message.ts`.
enum NoticeChannel {
  love(
    'love',
    'Kisses and hugs',
    'And when your partner says sorry or has a hard time.',
    Importance.high,
  ),
  messages(
    'messages',
    'Notes, voice notes and promises',
    'Things your partner wrote or said to you, and promises they use.',
    Importance.high,
  ),
  talk(
    'talk',
    'Talk requests',
    'When your partner wants to talk, and their answer to you.',
    Importance.max,
  ),
  daily(
    'daily',
    'Daily cards',
    'Today’s question and photo, and a reminder when yours is missing.',
    Importance.defaultImportance,
  ),
  days(
    'days',
    'Visits and special days',
    'Your next visit, birthdays and anniversaries.',
    Importance.defaultImportance,
  ),
  quiet(
    'quiet',
    'Quiet updates',
    'Good night, photo reactions, and whatever comes while you sleep. No sound.',
    Importance.low,
  );

  const NoticeChannel(this.id, this.label, this.about, this.importance);

  final String id;
  final String label;
  final String about;
  final Importance importance;

  static NoticeChannel of(String? id) =>
      values.where((channel) => channel.id == id).firstOrNull ?? messages;

  AndroidNotificationChannel get android => AndroidNotificationChannel(
        id,
        label,
        description: about,
        importance: importance,
        playSound: this != quiet,
        enableVibration: this != quiet,
      );
}

/// Where a tapped notification leads.
String placeToOpen(Map<String, dynamic> data) => switch (data['open']) {
      final String place
          when const {
            'question',
            'photo',
            'partner',
            'promise',
            'visit',
            'dates',
          }.contains(place) =>
        place,
      _ => 'home',
    };

/// Whether Home shows this by itself the moment it arrives, so a notification
/// on top of it would say everything twice.
bool homeShowsIt(Map<String, dynamic> data) {
  final tag = data['tag'];
  return tag is String &&
      tag != 'nudge' &&
      tag != 'reaction' &&
      !tag.startsWith('used:');
}
