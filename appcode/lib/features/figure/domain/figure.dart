import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';

enum HairStyle {
  short,
  long,
  curly,
  bun,
  bob,
  locs,
  buzz,
  covered,
  bald,
  quiff,
  fade,
  spiky,
  messy,
  ponytail,
  braids,
  pigtails,
  pixie,
}

enum HeldThing {
  flower,
  cup,
  book,
  camera,
  plant,
  controller,
  laptop,
  phone,
  boba,
  guitar,
  ball,
  teddy,
  cat,
  balloon,
  nothing,
}

/// One thing at a time on the head.
enum Headwear {
  none,
  cap,
  beanie,
  headphones,
  bow,
  flower,
  catEars,
  backCap,
  bucket,
  turban,
  hairband,
  sunHat,

  /// Only for a birthday or anniversary. Never offered, never saved.
  party,
  tiara,
}

/// Any number of these at once.
enum Extra {
  sunglasses,
  earrings,
  necklace,
  scarf,
  watch,
  chain,
  moustache,
  bracelet,
  bag,
}

enum FaceMood { calm, happy, excited, tired, sad, angry, devastated, asleep }

FaceMood faceForMood(String? mood, {bool asleep = false}) {
  if (asleep) return FaceMood.asleep;
  return switch (mood) {
    'Happy' => FaceMood.happy,
    'Excited' => FaceMood.excited,
    'Tired' => FaceMood.tired,
    'Sad' => FaceMood.sad,
    'Angry' || 'Overwhelmed' => FaceMood.angry,
    'Devastated' => FaceMood.devastated,
    _ => FaceMood.calm,
  };
}

/// What someone chose to be drawn as. [unsaid] is an answer too; null means
/// they were never asked.
enum Gender { woman, man, unsaid }

/// How someone is drawn. Saved with their profile.
@immutable
class Figure {
  const Figure({
    this.skin = 2,
    this.hair = HairStyle.short,
    this.hairColor = 0,
    this.held = HeldThing.flower,
    this.glasses = false,
    this.beard = false,
    this.headwear = Headwear.none,
    this.extras = const {},
    this.gender,
  });

  final int skin;
  final HairStyle hair;
  final int hairColor;
  final HeldThing held;
  final bool glasses;
  final bool beard;
  final Headwear headwear;
  final Set<Extra> extras;
  final Gender? gender;

  static const skins = <Color>[
    Color(0xFFFBDFC8),
    Color(0xFFF2C6A0),
    Color(0xFFDBA477),
    Color(0xFFB97F52),
    Color(0xFF8E5A3A),
    Color(0xFF673F2B),
  ];

  static const hairColors = <Color>[
    Color(0xFF2B2230),
    Color(0xFF5B2F22),
    Color(0xFF9A5A2C),
    Color(0xFFEBBB55),
    Color(0xFFC04A2E),
    Color(0xFFC3C6D2),
    Color(0xFFF08DB5),
    Color(0xFF5B9BEA),
  ];

  /// Cloth for a headscarf, picked with the same number as the hair colour.
  static const scarfColors = <Color>[
    Color(0xFF3F3750),
    Color(0xFFEE9DB4),
    Color(0xFFE3C8A4),
    Color(0xFFF2C75C),
    Color(0xFFD0745A),
    Color(0xFFF6F1F7),
    Color(0xFFB9A3E6),
    Color(0xFF86B3E3),
  ];

  /// Two people who have not drawn themselves yet still look different.
  static Figure defaultFor(String? role) => role == CoupleRole.bunny
      ? const Figure(
          skin: 3,
          hair: HairStyle.curly,
          hairColor: 1,
          held: HeldThing.boba,
        )
      : const Figure();

  Color get skinTone => skins[skin.clamp(0, skins.length - 1)];
  Color get hairTone => hairColors[hairColor.clamp(0, hairColors.length - 1)];

  Color get scarfTone =>
      scarfColors[hairColor.clamp(0, scarfColors.length - 1)];

  Figure copyWith({
    int? skin,
    HairStyle? hair,
    int? hairColor,
    HeldThing? held,
    bool? glasses,
    bool? beard,
    Headwear? headwear,
    Set<Extra>? extras,
    Gender? gender,
  }) =>
      Figure(
        skin: skin ?? this.skin,
        hair: hair ?? this.hair,
        hairColor: hairColor ?? this.hairColor,
        held: held ?? this.held,
        glasses: glasses ?? this.glasses,
        beard: beard ?? this.beard,
        headwear: headwear ?? this.headwear,
        extras: extras ?? this.extras,
        gender: gender ?? this.gender,
      );

  /// The same drawing, without an answer nobody gave.
  Figure withoutGender() => Figure(
        skin: skin,
        hair: hair,
        hairColor: hairColor,
        held: held,
        glasses: glasses,
        beard: beard,
        headwear: headwear,
        extras: extras,
      );

  Figure toggle(Extra extra) => copyWith(
      extras: extras.contains(extra)
          ? ({...extras}..remove(extra))
          : {...extras, extra});

  Map<String, dynamic> toJson() => {
        'skin': skin,
        'hair': hair.name,
        'hair_color': hairColor,
        'held': held.name,
        'glasses': glasses,
        'beard': beard,
        'headwear': headwear.name,
        'extras': [for (final extra in extras) extra.name],
        'gender': ?gender?.name,
      };

  /// Unknown or damaged values fall back one by one, never the whole figure.
  static Figure? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int index(Object? value, int length, int fallback) =>
        value is int && value >= 0 && value < length ? value : fallback;
    const base = Figure();
    final extras = raw['extras'];
    return Figure(
      skin: index(raw['skin'], skins.length, base.skin),
      hair: HairStyle.values.asNameMap()[raw['hair']] ?? base.hair,
      hairColor: index(raw['hair_color'], hairColors.length, base.hairColor),
      held: HeldThing.values.asNameMap()[raw['held']] ?? base.held,
      glasses: raw['glasses'] == true,
      beard: raw['beard'] == true,
      headwear:
          Headwear.values.asNameMap()[raw['headwear']] ?? base.headwear,
      extras: {
        if (extras is List)
          for (final name in extras) ?Extra.values.asNameMap()[name],
      },
      gender: Gender.values.asNameMap()[raw['gender']],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Figure &&
      skin == other.skin &&
      hair == other.hair &&
      hairColor == other.hairColor &&
      held == other.held &&
      glasses == other.glasses &&
      beard == other.beard &&
      headwear == other.headwear &&
      gender == other.gender &&
      extras.length == other.extras.length &&
      extras.containsAll(other.extras);

  @override
  int get hashCode => Object.hash(skin, hair, hairColor, held, glasses, beard,
      headwear, gender, Object.hashAllUnordered(extras));
}

enum TopKind {
  tee,
  shirt,
  hoodie,
  sweater,
  jacket,
  tank,
  kurta,
  dress,
  polo,
  jersey,
  blazer,
  blouse,
  cropTop,
}

enum BottomKind {
  jeans,
  trousers,
  joggers,
  shorts,
  skirt,
  cargos,
  leggings,
  longSkirt,
}

const topNames = {
  TopKind.tee: 'T-shirt',
  TopKind.shirt: 'Shirt',
  TopKind.hoodie: 'Hoodie',
  TopKind.sweater: 'Sweater',
  TopKind.jacket: 'Jacket',
  TopKind.tank: 'Tank top',
  TopKind.kurta: 'Kurta',
  TopKind.dress: 'Dress',
  TopKind.polo: 'Polo',
  TopKind.jersey: 'Jersey',
  TopKind.blazer: 'Blazer',
  TopKind.blouse: 'Blouse',
  TopKind.cropTop: 'Crop top',
};

const bottomNames = {
  BottomKind.jeans: 'Jeans',
  BottomKind.trousers: 'Trousers',
  BottomKind.joggers: 'Joggers',
  BottomKind.shorts: 'Shorts',
  BottomKind.skirt: 'Skirt',
  BottomKind.cargos: 'Cargos',
  BottomKind.leggings: 'Leggings',
  BottomKind.longSkirt: 'Long skirt',
};

const _colorNames = <(String, Color)>[
  ('white', Color(0xFFF7F4F0)),
  ('cream', Color(0xFFE8D9C4)),
  ('grey', Color(0xFFA6A8AD)),
  ('dark grey', Color(0xFF4A4E56)),
  ('black', Color(0xFF222222)),
  ('navy', Color(0xFF2A3F5F)),
  ('blue', Color(0xFF3F6FB5)),
  ('blue', Color(0xFF3C5680)),
  ('light blue', Color(0xFF8FB5D4)),
  ('green', Color(0xFF3E8E5A)),
  ('olive', Color(0xFF6A704C)),
  ('sage', Color(0xFF8A9A78)),
  ('mint', Color(0xFFA9DDBF)),
  ('yellow', Color(0xFFF5C842)),
  ('orange', Color(0xFFEB8A3C)),
  ('red', Color(0xFFCF3341)),
  ('burgundy', Color(0xFF7A3542)),
  ('pink', Color(0xFFEFA3B8)),
  ('hot pink', Color(0xFFE0457B)),
  ('lilac', Color(0xFFBCA7E8)),
  ('purple', Color(0xFF6F4AA5)),
  ('brown', Color(0xFF6B4A36)),
  ('tan', Color(0xFFC4A574)),
];

/// The nearest everyday word for a colour.
String colorName(Color color) {
  var best = 'white';
  var nearest = double.infinity;
  for (final (name, known) in _colorNames) {
    final r = color.r - known.r, g = color.g - known.g, b = color.b - known.b;
    final gap = 2 * r * r + 4 * g * g + 3 * b * b;
    if (gap < nearest) {
      nearest = gap;
      best = name;
    }
  }
  return best;
}

/// Today's clothes.
@immutable
class Clothes {
  const Clothes(
    this.top,
    this.bottom, {
    this.topKind = TopKind.tee,
    this.bottomKind = BottomKind.jeans,
  });

  final Color top;
  final Color bottom;
  final TopKind topKind;
  final BottomKind bottomKind;

  /// A dress is the whole outfit.
  bool get onePiece => topKind == TopKind.dress;

  /// "Olive hoodie, blue jeans".
  String get words {
    final first = '${colorName(top)} ${topNames[topKind]!.toLowerCase()}';
    final all = onePiece
        ? first
        : '$first, ${colorName(bottom)} '
            '${bottomNames[bottomKind]!.toLowerCase()}';
    return '${all[0].toUpperCase()}${all.substring(1)}';
  }

  static String _line(Color color, String kind) {
    final words = '${colorName(color)} ${kind.toLowerCase()}';
    return '${words[0].toUpperCase()}${words.substring(1)}';
  }

  /// "Olive hoodie" and "Blue jeans". A dress is one piece.
  List<String> get pieces => [
        _line(top, topNames[topKind]!),
        if (!onePiece) _line(bottom, bottomNames[bottomKind]!),
      ];

  /// Shown until someone picks today's outfit.
  static Clothes defaultFor(String? role, [Gender? gender]) =>
      switch (gender) {
        Gender.woman => const Clothes(Color(0xFFBCA7E8), Color(0xFF8FB5D4)),
        Gender.man => const Clothes(Color(0xFF8FB5D4), Color(0xFF2A3F5F)),
        Gender.unsaid => const Clothes(Color(0xFFF5C842), Color(0xFF3C5680)),
        null => role == CoupleRole.bunny
            ? const Clothes(Color(0xFFF7F4F0), Color(0xFF8FB5D4))
            : const Clothes(Color(0xFFF7F4F0), Color(0xFF3C5680)),
      };

  @override
  bool operator ==(Object other) =>
      other is Clothes &&
      top == other.top &&
      bottom == other.bottom &&
      topKind == other.topKind &&
      bottomKind == other.bottomKind;

  @override
  int get hashCode => Object.hash(top, bottom, topKind, bottomKind);
}
