import 'package:flutter/foundation.dart';

import '../figure/domain/figure.dart';

/// Something the two of them happen to share today.
@immutable
class Match {
  const Match(
    this.id,
    this.title,
    this.line, {
    this.gentle = false,
    this.party = false,
  });

  /// The same match is celebrated once a day.
  final String id;
  final String title;
  final String line;

  /// Shared bad days get closeness, not confetti.
  final bool gentle;

  /// A birthday or anniversary rather than something they share by chance.
  final bool party;
}

const _moods = {
  'Happy': Match('mood:Happy', 'Both happy!', 'Somebody write this down.'),
  'Excited': Match(
    'mood:Excited',
    'Double excited!',
    'The neighbours can hear you two.',
  ),
  'Tired': Match(
    'mood:Tired',
    'Both sleepy',
    'Nap date? Whoever wakes up first loses.',
    gentle: true,
  ),
  'Sad': Match(
    'mood:Sad',
    'Both a little sad',
    'You’ve got each other. Send a hug?',
    gentle: true,
  ),
  'Angry': Match(
    'mood:Angry',
    'Both grumpy',
    'You two against the world, then.',
    gentle: true,
  ),
  'Devastated': Match(
    'mood:Devastated',
    'A hard day for you both',
    'Hold hands for a bit?',
    gentle: true,
  ),
};

String _many(TopKind kind) => switch (kind) {
      TopKind.dress => 'dresses',
      final other => '${topNames[other]!.toLowerCase()}s',
    };

/// The best thing two outfits have in common, if anything.
Match? outfitMatch(Clothes? a, Clothes? b) {
  if (a == null || b == null) return null;
  final color = colorName(a.top);
  final sameColor = color == colorName(b.top);
  final sameKind = a.topKind == b.topKind;
  final sameBottom = a.bottomKind == b.bottomKind &&
      colorName(a.bottom) == colorName(b.bottom);
  if (sameColor && sameKind) {
    if (a.onePiece || sameBottom) {
      return const Match(
        'outfit:all',
        'Total twins!',
        'Head to toe. Who copied who?',
      );
    }
    return Match(
      'outfit:top',
      'Matching ${_many(a.topKind)}!',
      'Both in $color. Did you two plan this?',
    );
  }
  if (sameColor) {
    return Match(
      'outfit:color',
      'Twinning in $color!',
      'Great minds dress alike.',
    );
  }
  // Two T-shirts are not a coincidence worth a party.
  if (sameKind && a.topKind != TopKind.tee) {
    return Match(
      'outfit:kind',
      '${topNames[a.topKind]} buddies!',
      'Different colours, same idea.',
    );
  }
  return null;
}

/// Everything you match on right now, clothes first.
List<Match> matchesFor({
  String? myMood,
  String? theirMood,
  bool asleep = false,
  Clothes? myClothes,
  Clothes? theirClothes,
}) {
  String? known(String? mood) => mood == 'Overwhelmed' ? 'Angry' : mood;
  final mood = known(myMood);
  return [
    ?outfitMatch(myClothes, theirClothes),
    if (!asleep && mood != null && mood == known(theirMood)) ?_moods[mood],
  ];
}
