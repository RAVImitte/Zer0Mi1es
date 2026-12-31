import 'package:flutter/foundation.dart';

enum PetKind { dog, cat, tree }

/// How it is doing today, apart from how far it has grown.
enum PetMood { happy, content, hungry, lonely }

const petKindNames = {
  PetKind.dog: 'Dog',
  PetKind.cat: 'Cat',
  PetKind.tree: 'Tree',
};

const _stages = {
  PetKind.dog: ['Newborn', 'Puppy', 'Young dog', 'Grown dog', 'Top dog'],
  PetKind.cat: ['Newborn', 'Kitten', 'Young cat', 'Grown cat', 'Cool cat'],
  PetKind.tree: ['Seed', 'Sprout', 'Little tree', 'Big tree', 'In bloom'],
};

const petStages = 5;

String stageName(PetKind kind, int stage) =>
    _stages[kind]![stage.clamp(1, petStages) - 1];

/// The one thing they raise together. The server works all of this out, so both
/// phones always say the same.
@immutable
class Pet {
  const Pet({
    required this.kind,
    required this.name,
    this.stage = 1,
    this.points = 10,
    this.from = 0,
    this.to = 20,
    this.bowl = 0,
    this.bowlSize = 12,
    this.uses = 4,
    this.quiet = 0,
    this.together = false,
    this.today = const {},
    this.worth = const {},
  });

  final PetKind kind;
  final String name;

  /// 1 to [petStages].
  final int stage;
  final int points;

  /// Where this stage starts, and where the next one does.
  final int from;
  final int to;

  /// What is in the bowl today, how much fits, and how much a day uses up.
  final int bowl;
  final int bowlSize;
  final int uses;

  /// Full days in a row without anything in the bowl.
  final int quiet;

  /// They are in the same place, so it needs nothing.
  final bool together;

  /// Who did what today.
  final Map<String, ({bool mine, bool theirs})> today;
  final Map<String, int> worth;

  String get stageText => stageName(kind, stage);
  bool get full => bowl >= bowlSize;
  bool get fed => together || bowl >= uses;

  /// 0 to 1 towards the next stage.
  double get progress =>
      to <= from ? 1 : ((points - from) / (to - from)).clamp(0.0, 1.0);

  PetMood get mood {
    if (fed) return PetMood.happy;
    if (bowl > 0) return PetMood.content;
    return quiet >= 2 ? PetMood.lonely : PetMood.hungry;
  }

  /// How it starts the next day: as big as before, with an empty bowl.
  Pet nextDay() => Pet.fromJson({...toJson(), 'bowl': 0, 'together': false})!;

  /// Enough to draw it. What each person did today is always asked for again.
  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'name': name,
    'stage': stage,
    'points': points,
    'from': from,
    'to': to,
    'bowl': bowl,
    'bowl_size': bowlSize,
    'uses': uses,
    'quiet': quiet,
    'together': together,
  };

  static Pet? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = PetKind.values.asNameMap()[raw['kind']];
    if (kind == null) return null;
    int number(String key, int fallback) =>
        (raw[key] as num?)?.toInt() ?? fallback;
    final today = raw['today'], worth = raw['worth'];
    return Pet(
      kind: kind,
      name: '${raw['name'] ?? ''}'.trim(),
      stage: number('stage', 1).clamp(1, petStages),
      points: number('points', 0),
      from: number('from', 0),
      to: number('to', 1),
      bowl: number('bowl', 0),
      bowlSize: number('bowl_size', 12),
      uses: number('uses', 4),
      quiet: number('quiet', 0),
      together: raw['together'] == true,
      today: {
        if (today is Map)
          for (final MapEntry(:key, :value) in today.entries)
            if (value is Map)
              '$key': (
                mine: value['mine'] == true,
                theirs: value['theirs'] == true,
              ),
      },
      worth: {
        if (worth is Map)
          for (final MapEntry(:key, :value) in worth.entries)
            if (value is num) '$key': value.toInt(),
      },
    );
  }
}

/// One line about how it is, with the next thing to do.
String petLine(Pet pet, String partner) {
  final tree = pet.kind == PetKind.tree;
  final short = pet.uses - pet.bowl;
  if (pet.together) {
    return 'You’re together, so ${pet.name} needs nothing at all.';
  }
  if (pet.full) {
    return tree
        ? '${pet.name} had all the water it can take today.'
        : 'The bowl is full. ${pet.name} loves you both.';
  }
  if (pet.fed) {
    return 'Enough for today. More helps ${pet.name} grow faster.';
  }
  if (pet.mood == PetMood.lonely) {
    return '${pet.name} misses you two. $short '
        '${short == 1 ? 'heart' : 'hearts'} today and it feels better.';
  }
  return tree
      ? '$short more ${short == 1 ? 'heart' : 'hearts'} and ${pet.name} won’t '
            'dry out.'
      : '$short more ${short == 1 ? 'heart' : 'hearts'} and ${pet.name} won’t '
            'go hungry.';
}
