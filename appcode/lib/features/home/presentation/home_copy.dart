import 'widgets/hold_menu.dart';
import '../../today/presentation/providers/ritual_providers.dart';

/// Whether you could reach each other right now. Null when there is nothing
/// useful to say.
///
/// "Both awake" is only claimed when nobody said good night and it is a
/// reasonable hour for both. Otherwise it states the partner's time. [free] says
/// until when, once the two of them can talk.
String? bandText({
  required String partner,
  required bool iAmAsleep,
  required bool theyAreAsleep,
  required int myHour,
  int? theirHour,
  String? theirTime,
  String? myMood,
  String? theirMood,
  String? free,
  bool theyUsuallySleep = false,
}) {
  if (iAmAsleep && theyAreAsleep) return 'Both asleep';
  if (theyAreAsleep) return '$partner is asleep';
  if (iAmAsleep) return 'You said good night';
  // What the button above this line can do for a hard mood.
  switch ((isHardMood(myMood), isHardMood(theirMood))) {
    case (true, true):
      return 'Helps you both calm down';
    case (true, false):
      return 'Helps you calm down';
    case (false, true):
      return 'Helps $partner calm down';
    case (false, false):
      break;
  }
  bool late(int hour) => hour < 6;
  if (theirHour != null &&
      (late(theirHour) || theyUsuallySleep) &&
      theirTime != null) {
    return 'It’s $theirTime for $partner';
  }
  if (theirHour == null || late(myHour)) return null;
  return free ?? 'Both awake';
}

/// Everything someone can feel here, the good ones first.
const kMoods = [
  kCalm, 'Happy', 'Excited', 'Tired', //
  'Sad', 'Angry', 'Devastated',
];

const _hard = {'Sad', 'Devastated', 'Angry', 'Overwhelmed'};

bool isHardMood(String? mood) => _hard.contains(mood);

/// What holding hands, or a hug that helped, turns a hard mood into.
const kCalm = 'Calm';

/// Said on Home when the partner adds something while you are looking at it.
/// Null when it was you, or nothing changed.
String? partnerAdded(
  PairState? before,
  PairState? now, {
  required bool photo,
  required String partner,
}) => switch ((before, now)) {
      (PairState.none, PairState.theirs) => photo
          ? '$partner added a photo. Add yours to unlock it'
          : '$partner answered. Answer to unlock it',
      (PairState.mine, PairState.both) => photo
          ? '$partner’s photo is here. Take a look'
          : '$partner answered too. Take a look',
      _ => null,
    };

/// Sent the moment they are picked, except a promise, which needs words. A hug
/// comes first on a hard day.
List<SendOption> loveOptions(String? theirMood) {
  const kiss = SendOption('Kiss', 'Kiss', now: true);
  const hug = SendOption('Hug', 'Hug', now: true);
  const sorry = SendOption('Sorry', 'Sorry', now: true);
  const promise = SendOption('promise', 'Promise');
  return isHardMood(theirMood)
      ? const [hug, kiss, sorry, promise]
      : const [kiss, hug, sorry, promise];
}

/// These need words, so they open first.
List<SendOption> messageOptions({int newVoices = 0}) => [
      const SendOption('note', 'Note'),
      SendOption('voice', 'Voice',
          badge: newVoices == 0 ? null : '$newVoices new'),
      const SendOption('draw', 'Draw'),
      const SendOption('talk', 'Talk'),
    ];

/// Asked after something kind arrives on a hard day.
String comfortText(String type, String partner) => switch (type) {
      'Kiss' => 'Did $partner’s kiss help?',
      'Hug' => 'Did $partner’s hug help?',
      _ => 'Did $partner’s sorry help?',
    };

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
