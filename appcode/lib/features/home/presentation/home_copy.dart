import 'widgets/hold_menu.dart';

/// Whether you could reach each other right now. Null when there is nothing
/// useful to say.
///
/// "Both awake" is only claimed when nobody said good night and it is a
/// reasonable hour for both. Otherwise it states the partner's time.
String? bandText({
  required String partner,
  required bool iAmAsleep,
  required bool theyAreAsleep,
  required int myHour,
  int? theirHour,
  String? theirTime,
}) {
  if (iAmAsleep && theyAreAsleep) return 'Both asleep';
  if (theyAreAsleep) return '$partner is asleep';
  if (iAmAsleep) return 'You said good night';
  bool late(int hour) => hour < 6;
  if (theirHour != null && late(theirHour) && theirTime != null) {
    return 'It’s $theirTime for $partner';
  }
  if (theirHour == null || late(myHour)) return null;
  return 'Both awake';
}

const _hard = {'Sad', 'Devastated', 'Angry', 'Overwhelmed'};

/// Sent the moment they are picked. A hug comes first on a hard day.
List<SendOption> loveOptions(String? theirMood) {
  const kiss = SendOption('Kiss', 'Kiss', now: true);
  const hug = SendOption('Hug', 'Hug', now: true);
  const sorry = SendOption('Sorry', 'Sorry', now: true);
  return _hard.contains(theirMood)
      ? const [hug, kiss, sorry]
      : const [kiss, hug, sorry];
}

/// These need words, so they open first.
List<SendOption> messageOptions({int newVoices = 0}) => [
      const SendOption('note', 'Note'),
      SendOption('voice', 'Voice',
          badge: newVoices == 0 ? null : '$newVoices new'),
      const SendOption('talk', 'Talk'),
      const SendOption('promise', 'Promise'),
    ];

/// Said while a gesture plays, once it is true.
String sentText(String type, String partner) => switch (type) {
      'Kiss' => 'Kiss sent to $partner',
      'Hug' => 'Hug sent to $partner',
      'Sorry' => 'Sorry sent to $partner',
      _ => '$type sent to $partner',
    };

String receivedText(String type, String partner) => switch (type) {
      'Kiss' => '$partner kissed you',
      'Hug' => '$partner hugged you',
      'Sorry' => '$partner says sorry',
      'Promise' => '$partner made you a promise',
      'Note' => '$partner sent you a note',
      _ => '$partner sent you something',
    };
