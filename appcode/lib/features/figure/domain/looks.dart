import '../../../core/constants/app_constants.dart';
import 'figure.dart';

/// What each choice is called wherever it is asked.
const genderNames = {
  Gender.woman: 'Woman',
  Gender.man: 'Man',
  Gender.unsaid: 'Just me',
};

/// Ready-made people to start from, so nobody begins with a stranger's face.
List<Figure> looksFor(Gender? gender) => switch (gender) {
      Gender.woman => const [
          Figure(
            gender: Gender.woman,
            hair: HairStyle.long,
            hairColor: 1,
          ),
          Figure(
            gender: Gender.woman,
            hair: HairStyle.bob,
            held: HeldThing.boba,
            headwear: Headwear.bow,
          ),
          Figure(
            gender: Gender.woman,
            hair: HairStyle.bun,
            hairColor: 2,
            held: HeldThing.book,
            glasses: true,
            extras: {Extra.earrings},
          ),
          Figure(
            gender: Gender.woman,
            hair: HairStyle.curly,
            hairColor: 1,
            held: HeldThing.camera,
            headwear: Headwear.flower,
          ),
        ],
      Gender.man => const [
          Figure(gender: Gender.man, held: HeldThing.cup),
          Figure(
            gender: Gender.man,
            hair: HairStyle.curly,
            hairColor: 1,
            held: HeldThing.guitar,
          ),
          Figure(
            gender: Gender.man,
            hairColor: 2,
            held: HeldThing.book,
            glasses: true,
            beard: true,
          ),
          Figure(
            gender: Gender.man,
            hair: HairStyle.buzz,
            held: HeldThing.controller,
            headwear: Headwear.headphones,
          ),
        ],
      _ => const [
          Figure(
            gender: Gender.unsaid,
            hair: HairStyle.bob,
            held: HeldThing.plant,
          ),
          Figure(
            gender: Gender.unsaid,
            hair: HairStyle.curly,
            hairColor: 1,
            held: HeldThing.boba,
          ),
          Figure(
            gender: Gender.unsaid,
            hairColor: 2,
            held: HeldThing.cat,
            glasses: true,
          ),
          Figure(
            gender: Gender.unsaid,
            hair: HairStyle.locs,
            held: HeldThing.guitar,
            headwear: Headwear.beanie,
          ),
        ],
    };

/// How to draw someone. Accounts from before the app asked have no gender
/// saved: there, bunny is taken to be a woman and bear a man until they choose.
/// An answer, "Just me" included, always wins.
Figure figureOf(Figure? saved, String? role) {
  if (saved?.gender != null) return saved!;
  final gender = switch (role) {
    CoupleRole.bunny => Gender.woman,
    CoupleRole.bear => Gender.man,
    _ => null,
  };
  final standIn = Figure.defaultFor(role);
  if (gender == null) return saved ?? standIn;
  return saved?.copyWith(gender: gender) ??
      looksFor(gender).first.copyWith(skin: standIn.skin);
}

/// Someone who has only picked a ready-made look gets a new one. Anything they
/// chose themselves is never undone.
Figure withGender(Figure figure, Gender gender) {
  if (figure.gender == gender) return figure;
  bool same(Figure look) =>
      look.copyWith(skin: figure.skin, gender: gender) ==
      figure.copyWith(gender: gender);
  final untouched = [
    const Figure(),
    Figure.defaultFor(CoupleRole.bunny),
    for (final one in Gender.values) ...looksFor(one),
  ].any(same);
  return untouched
      ? looksFor(gender).first.copyWith(skin: figure.skin)
      : figure.copyWith(gender: gender);
}

/// Offered to women and to "Just me".
const _womens = <Object>{
  HairStyle.long,
  HairStyle.bob,
  HairStyle.bun,
  HairStyle.covered,
  HairStyle.locs,
  HairStyle.ponytail,
  HairStyle.braids,
  HairStyle.pigtails,
  HairStyle.pixie,
  Headwear.bow,
  Headwear.flower,
  Headwear.catEars,
  Headwear.hairband,
  Headwear.sunHat,
  Headwear.tiara,
  Extra.earrings,
  Extra.necklace,
  Extra.bracelet,
  Extra.bag,
  TopKind.dress,
  TopKind.blouse,
  TopKind.cropTop,
  BottomKind.skirt,
  BottomKind.longSkirt,
  BottomKind.leggings,
};

/// Offered to men and to "Just me".
const _mens = <Object>{
  HairStyle.short,
  HairStyle.buzz,
  HairStyle.bald,
  HairStyle.quiff,
  HairStyle.fade,
  HairStyle.spiky,
  HairStyle.messy,
  Headwear.backCap,
  Headwear.turban,
  Extra.chain,
  TopKind.shirt,
  TopKind.polo,
  TopKind.jersey,
  TopKind.blazer,
  BottomKind.cargos,
};

/// The choices for someone, with what suits them [first]. What they already
/// have on in [worn] is always there, so nothing vanishes while in use.
Map<K, String> offered<K extends Object>(
  Map<K, String> all,
  Gender? gender, {
  required List<K> first,
  required Set<K> worn,
}) => {
      for (final key in [...first, ...all.keys])
        if (worn.contains(key) ||
            !switch (gender) {
              Gender.man => _womens,
              Gender.woman => _mens,
              _ => const <Object>{},
            }.contains(key))
          key: ?all[key],
    };

/// A beard and moustache, offered once someone says they could suit them. One
/// already worn stays in reach, so it can be taken off.
bool offersBeard(Figure figure) =>
    figure.beard ||
    figure.extras.contains(Extra.moustache) ||
    figure.gender == Gender.man ||
    figure.gender == Gender.unsaid;

List<HairStyle> hairFirst(Gender? gender) => switch (gender) {
      Gender.woman => const [
          HairStyle.long,
          HairStyle.ponytail,
          HairStyle.bob,
          HairStyle.bun,
          HairStyle.curly,
          HairStyle.braids,
          HairStyle.pigtails,
          HairStyle.pixie,
        ],
      Gender.man => const [
          HairStyle.short,
          HairStyle.quiff,
          HairStyle.fade,
          HairStyle.messy,
          HairStyle.spiky,
          HairStyle.curly,
          HairStyle.buzz,
        ],
      _ => const [],
    };

List<Headwear> headwearFirst(Gender? gender) => switch (gender) {
      Gender.woman => const [
          Headwear.none,
          Headwear.bow,
          Headwear.flower,
          Headwear.hairband,
          Headwear.catEars,
          Headwear.sunHat,
          Headwear.tiara,
        ],
      Gender.man => const [
          Headwear.none,
          Headwear.cap,
          Headwear.backCap,
          Headwear.beanie,
          Headwear.bucket,
          Headwear.turban,
        ],
      _ => const [],
    };

List<Extra> extrasFirst(Gender? gender) => switch (gender) {
      Gender.woman => const [
          Extra.earrings,
          Extra.necklace,
          Extra.bracelet,
          Extra.bag,
        ],
      Gender.man => const [Extra.watch, Extra.chain],
      _ => const [],
    };

List<TopKind> topsFirst(Gender? gender) => switch (gender) {
      Gender.woman => const [
          TopKind.dress,
          TopKind.tee,
          TopKind.blouse,
          TopKind.cropTop,
          TopKind.kurta,
          TopKind.sweater,
          TopKind.hoodie,
        ],
      Gender.man => const [
          TopKind.tee,
          TopKind.shirt,
          TopKind.polo,
          TopKind.hoodie,
          TopKind.jersey,
          TopKind.blazer,
          TopKind.jacket,
          TopKind.sweater,
          TopKind.kurta,
        ],
      _ => const [],
    };

List<BottomKind> bottomsFirst(Gender? gender) => switch (gender) {
      Gender.woman => const [
          BottomKind.jeans,
          BottomKind.skirt,
          BottomKind.leggings,
          BottomKind.longSkirt,
        ],
      Gender.man => const [
          BottomKind.jeans,
          BottomKind.cargos,
          BottomKind.trousers,
        ],
      _ => const [],
    };

/// How to write about someone. "They" until they say otherwise.
enum Pronouns {
  she('she', 'her', 'her', 's'),
  he('he', 'him', 'his', 's'),
  they('they', 'them', 'their', '');

  const Pronouns(this.subject, this.object, this.owner, this.verb);

  final String subject;
  final String object;
  final String owner;

  /// "she answers", "they answer".
  final String verb;

  bool get many => this == they;
  String get are => many ? 'they are' : '$subject is';
  String get short => many ? 'they’re' : '$subject’s';
  String get subjectFirst => '${subject[0].toUpperCase()}${subject.substring(1)}';

  static Pronouns of(Gender? gender) => switch (gender) {
        Gender.woman => she,
        Gender.man => he,
        _ => they,
      };
}
