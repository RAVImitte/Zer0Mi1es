import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/constants/app_constants.dart';
import 'package:zer0mi1es/core/utils/clock_text.dart';
import 'package:zer0mi1es/core/utils/iso_date.dart';
import 'package:zer0mi1es/features/canvas/domain/stroke.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/couple/presentation/couple_screen.dart';
import 'package:zer0mi1es/features/deck/data/deck_repository.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/domain/looks.dart';
import 'package:zer0mi1es/features/home/presentation/home_copy.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/stage_art.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/visit/data/visit_repository.dart';
import 'package:zer0mi1es/features/visit/presentation/countdown_card.dart';
import 'package:zer0mi1es/features/deck/domain/highlight.dart';
import 'package:zer0mi1es/features/deck/domain/kept_day.dart';

void main() {
  test('both phones agree on the day, wherever they are', () {
    final instant = DateTime.utc(2026, 12, 31, 23, 30);
    expect(sharedDay(now: instant), '2026-12-31');
    expect(sharedDay(now: instant.toLocal()), '2026-12-31');
    expect(sharedDay(now: instant, offset: 1), '2027-01-01');
    expect(nextSharedDay(instant).toUtc(), DateTime.utc(2027));
  });

  test('time difference reads naturally', () {
    String? d(int theirs, int mine) =>
        offsetText(Duration(minutes: theirs), Duration(minutes: mine));
    expect(d(0, 0), isNull);
    expect(d(60, 0), '1 hour ahead');
    expect(d(330, -60), '6½ hours ahead');
    expect(d(0, 90), '1½ hours behind');
    expect(d(345, 330), '¼ hour ahead');
    expect(clockText(DateTime(2026, 1, 1, 0, 5)), '12:05 am');
    expect(clockText(DateTime(2026, 1, 1, 12)), '12:00 pm');
  });

  test('the band only claims both are awake when that is likely', () {
    String? band({
      bool me = false,
      bool them = false,
      int mine = 10,
      int? theirs = 18,
    }) =>
        bandText(
          partner: 'Mira',
          iAmAsleep: me,
          theyAreAsleep: them,
          myHour: mine,
          theirHour: theirs,
          theirTime: theirs == null ? null : '3:00 am',
        );
    expect(band(), 'Both awake');
    expect(band(theirs: 3), 'It’s 3:00 am for Mira');
    expect(band(theirs: null), isNull);
    expect(band(them: true), 'Mira is asleep');
    expect(band(me: true), 'You said good night');
    expect(band(me: true, them: true), 'Both asleep');
  });

  test('a hug comes first on a hard day, and nothing goes missing', () {
    final normal = loveOptions('Happy'), hard = loveOptions('Sad');
    expect(normal.first.id, 'Kiss');
    expect(hard.first.id, 'Hug');
    expect(hard.map((o) => o.id).toSet(), normal.map((o) => o.id).toSet());
    // A promise needs words, so it opens first.
    expect([for (final o in hard) if (!o.now) o.id], ['promise']);
    expect(messageOptions().any((o) => o.now), isFalse,
        reason: 'words are never sent by a slip of the finger');
  });

  test('gender is kept with the figure, and older figures have none', () {
    for (final gender in Gender.values) {
      for (final look in looksFor(gender)) {
        expect(look.gender, gender);
        expect(Figure.fromJson(look.toJson()), look);
      }
    }
    expect(const Figure().toJson().containsKey('gender'), isFalse);
    expect(Figure.fromJson({'hair': 'bob'})!.gender, isNull);
    expect(Figure.fromJson({'gender': 'nonsense'})!.gender, isNull);
  });

  test('older accounts: bunny is a woman and bear a man until they choose', () {
    expect(figureOf(null, 'bunny'),
        looksFor(Gender.woman).first.copyWith(skin: 3));
    expect(figureOf(null, 'bear'), looksFor(Gender.man).first);
    expect(figureOf(null, null), const Figure());
    // What they drew stays exactly as it was.
    const mine = Figure(hair: HairStyle.bun, headwear: Headwear.bow);
    expect(figureOf(mine, 'bunny'), mine.copyWith(gender: Gender.woman));
    // Their own answer wins, and nobody unpaired is guessed at.
    for (final gender in Gender.values) {
      for (final role in ['bear', 'bunny', null]) {
        final chosen = mine.copyWith(gender: gender);
        expect(figureOf(chosen, role), chosen);
      }
    }
    expect(figureOf(mine, null).gender, isNull);
  });

  test('choosing a gender never undoes what someone drew themselves', () {
    final fresh = withGender(const Figure(skin: 4), Gender.woman);
    expect(fresh, looksFor(Gender.woman).first.copyWith(skin: 4));
    // Still only ready-made, so it changes again.
    expect(withGender(fresh, Gender.man).hair, HairStyle.short);
    const mine = Figure(hair: HairStyle.locs, hairColor: 6, beard: true);
    expect(withGender(mine, Gender.woman),
        mine.copyWith(gender: Gender.woman));
  });

  test('women and men get their own choices, and Just me gets all', () {
    Set<TopKind> tops(Gender? g, [Set<TopKind> worn = const {}]) =>
        offered(topNames, g, first: topsFirst(g), worn: worn).keys.toSet();
    Set<BottomKind> bottoms(Gender? g) => offered(bottomNames, g,
        first: bottomsFirst(g), worn: const <BottomKind>{}).keys.toSet();
    for (final gender in [null, Gender.unsaid]) {
      expect(tops(gender), TopKind.values.toSet());
      expect(bottoms(gender), BottomKind.values.toSet());
    }
    expect(tops(Gender.man), containsAll([TopKind.polo, TopKind.blazer]));
    expect(tops(Gender.man).intersection(
        {TopKind.dress, TopKind.blouse, TopKind.cropTop}), isEmpty);
    expect(tops(Gender.woman), containsAll([TopKind.dress, TopKind.blouse]));
    expect(tops(Gender.woman).intersection(
        {TopKind.polo, TopKind.jersey, TopKind.blazer}), isEmpty);
    expect(bottoms(Gender.man), contains(BottomKind.cargos));
    expect(bottoms(Gender.man), isNot(contains(BottomKind.skirt)));
    expect(bottoms(Gender.woman), isNot(contains(BottomKind.cargos)));
    // Between them, nothing is lost.
    expect(tops(Gender.man).union(tops(Gender.woman)),
        TopKind.values.toSet());
    expect(bottoms(Gender.man).union(bottoms(Gender.woman)),
        BottomKind.values.toSet());
    // Already wearing one: it stays, so it can be seen and changed.
    expect(tops(Gender.man, {TopKind.dress}), contains(TopKind.dress));
    // The database takes letters only, at most 20.
    for (final name in [
      ...TopKind.values.map((k) => k.name),
      ...BottomKind.values.map((k) => k.name),
    ]) {
      expect(name, matches(RegExp(r'^[A-Za-z]{1,20}$')));
    }
    // The biggest figure still fits the database's limit.
    final all = Figure(
        extras: Extra.values.toSet(),
        gender: Gender.unsaid,
        headwear: Headwear.headphones,
        hair: HairStyle.pigtails);
    expect(jsonEncode(all.toJson()).length, lessThan(900));
    expect(Figure.fromJson(all.toJson()), all);
  });

  test('people are written about the way they chose', () {
    String line(Gender? gender) {
      final they = Pronouns.of(gender);
      return 'See how ${they.are} once ${they.subject} answer${they.verb}';
    }
    expect(line(Gender.woman), 'See how she is once she answers');
    expect(line(Gender.man), 'See how he is once he answers');
    expect(line(Gender.unsaid), 'See how they are once they answer');
    expect(line(null), line(Gender.unsaid));
  });

  test('a figure survives saving, and damaged data falls back', () {
    const figure = Figure(
        skin: 4,
        hair: HairStyle.locs,
        hairColor: 6,
        held: HeldThing.controller,
        headwear: Headwear.headphones,
        extras: {Extra.scarf, Extra.earrings});
    expect(Figure.fromJson(figure.toJson()), figure);
    expect(Figure.fromJson(null), isNull);
    final odd = Figure.fromJson({
      'skin': 99, 'hair': 'mohawk', 'beard': true, //
      'headwear': 7, 'extras': ['cape', 3],
    });
    expect(odd, const Figure(beard: true));
  });

  test('repeated gestures share a card, words never do', () {
    AwayDrop drop(String type, [String? message]) =>
        AwayDrop(type: type, message: message, createdAt: DateTime(2026));
    final grouped = groupDrops([
      drop('Kiss'), drop('Kiss'), drop('Note', 'a'), drop('Note', 'b'), //
      drop('Kiss'),
    ]);
    expect(grouped.map((d) => (d.type, d.count)),
        [('Kiss', 2), ('Note', 1), ('Note', 1), ('Kiss', 1)]);
  });

  test('only days both answered join the deck', () {
    Map<String, dynamic> day(String date, List<(String, String)> answers) => {
          'date': date,
          'question': 'Q $date',
          'daily_answers': [
            for (final (user, text) in answers)
              {'user_id': user, 'answer': text, 'guess': ''},
          ],
        };
    final kept = keptDays(
      uid: 'me',
      questions: [
        day('2026-10-03', [('me', 'a'), ('mira', 'b')]),
        day('2026-10-02', [('me', 'a')]),
        day('2026-10-01', [('me', 'a'), ('mira', '  ')]),
      ],
      photos: [
        {'date': '2026-10-03', 'user_id': 'me', 'storage_path': 'p'},
      ],
      outfits: [],
    );
    expect(kept.map((d) => d.question), ['Q 2026-10-03']);
    expect(kept.single.partnerAnswer, 'b');
    expect(kept.single.myPhoto, isNull, reason: 'one photo is not a pair');
  });

  test('a tile only asks for you when something is yours to do', () {
    expect(pairStatus(PairState.none, opened: false), 'Your turn');
    expect(pairStatus(PairState.theirs, opened: false), 'Unlock it');
    expect(pairStatus(PairState.mine, opened: false), 'Waiting');
    expect(pairStatus(PairState.both, opened: false), 'Open it');
    expect(pairStatus(PairState.both, opened: true), 'Done');
    expect(pairStatus(null, opened: false), 'Today');
    const day = TodayStatus(
        question: PairState.both,
        photo: PairState.mine,
        outfit: PairState.theirs);
    expect(outfitStatus(day), 'Your turn', reason: 'only theirs is picked');
    expect(outfitStatus(null), 'Today');
    // One look per stage, so colour alone never has two meanings.
    expect({for (final stage in CardStage.values) stage.fill}.length,
        CardStage.values.length);
    for (final stage in CardStage.values) {
      final a = stage.fill.computeLuminance(), b = stage.ink.computeLuminance();
      final ratio = (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: '$stage is readable');
    }
  });

  test('clothes are named the way people say them', () {
    expect(
        const Clothes(Color(0xFF6A704C), Color(0xFF3F6FB5),
                topKind: TopKind.hoodie)
            .words,
        'Olive hoodie, blue jeans');
    expect(
        const Clothes(Color(0xFFCF3341), Color(0xFF222222),
                topKind: TopKind.dress)
            .words,
        'Red dress');
    final saved = clothesFromRow({
      'top_color': '#6A704C',
      'bottom_color': '#222222',
      'top_kind': 'kurta',
      'bottom_kind': null,
    });
    expect(saved!.topKind, TopKind.kurta);
    expect(saved.bottomKind, BottomKind.jeans, reason: 'older outfits');
  });

  test('a forgotten good morning wears off', () {
    final night = DateTime.utc(2026, 10, 14, 22);
    bool at(int hours, [String signal = 'goodNight']) =>
        stillAsleep(signal, night, night.add(Duration(hours: hours)));
    expect(at(7), isTrue);
    expect(at(11), isFalse);
    expect(at(1, 'goodMorning'), isFalse);
    expect(stillAsleep('goodNight', null, night), isFalse);
  });

  test('the memory shown large is the one that means most', () {
    KeptDay day(int y, int m, int d, {bool photos = false}) => KeptDay(
          date: DateTime(y, m, d),
          question: 'q',
          myAnswer: 'a',
          partnerAnswer: 'b',
          myPhoto: photos ? 'x' : null,
          partnerPhoto: photos ? 'y' : null,
        );
    final now = DateTime(2026, 10, 14, 9);
    String? why(List<KeptDay> days) => highlightOf(days, now)?.why;
    final today = day(2026, 10, 14), recent = day(2026, 10, 12);
    final photo = day(2026, 10, 2, photos: true);
    expect(why([]), isNull);
    expect(why([today, recent]), 'Your latest day');
    expect(why([today, recent, photo]), 'Your latest photos');
    expect(why([photo, day(2026, 9, 14)]), 'One month ago today');
    expect(why([photo, day(2026, 9, 14), day(2026, 7, 14)]),
        '3 months ago today');
    expect(why([day(2025, 10, 14), day(2025, 9, 14), photo]),
        'One year ago today');
    expect(why([day(2025, 10, 14), day(2024, 10, 14)]), '2 years ago today');
  });

  test('the dots between them are even, and shrink with the days', () {
    var before = 99;
    for (final left in [null, 45, 30, 21, 14, 7, 4]) {
      final apart = apartFor(left);
      final dots = dotsFor(apart);
      expect(dots, isNotEmpty, reason: '$left days');
      expect(dots.length, lessThanOrEqualTo(before));
      before = dots.length;
      if (dots.length < 2) continue;
      expect(apart / 2 - dots.last, closeTo(66, 0.01),
          reason: 'as far from their shoes on every day');
      final step = dots[1] - dots[0];
      expect(step, inInclusiveRange(14, 34));
      for (var i = 1; i < dots.length; i++) {
        expect(dots[i] - dots[i - 1], closeTo(step, 0.01));
      }
    }
    expect(dotsFor(apartFor(21)).length, greaterThan(1));
  });

  test('they stand closer every day, and never drift apart', () {
    expect(closeness(1), 1);
    expect(closeness(400), 0);
    for (var left = 2; left <= 60; left++) {
      expect(closeness(left), lessThanOrEqualTo(closeness(left - 1)));
    }
  });

  test('a mood fades after half a day, whatever it was', () {
    final now = DateTime.utc(2026, 10, 14, 20);
    Map<String, dynamic> row(Duration ago) => {
          'mood': 'Angry',
          'updated_at': now.subtract(ago).toIso8601String(),
        };
    expect(moodNow(row(const Duration(hours: 11, minutes: 59)), now), 'Angry');
    expect(moodNow(row(const Duration(hours: 12)), now), isNull);
    expect(moodNow(row(const Duration(days: 115)), now), isNull);
    // A phone whose clock runs ahead is not wiped.
    expect(moodNow(row(const Duration(minutes: -5)), now), 'Angry');
    expect(moodNow({'mood': 'Happy'}, now), 'Happy');
  });

  test('the visit counts whole days, across clock changes', () {
    final late = DateTime(2026, 10, 24, 23, 59);
    expect(visitText(DateTime(2026, 10, 26), late), '2 days until you meet');
    expect(visitText(DateTime(2026, 10, 25), late), '1 day until you meet');
    expect(visitText(DateTime(2026, 10, 24), late), 'You meet today');
    expect(visitText(DateTime(2026, 10, 23), late), isNull);
  });

  test('drawings keep their shape, and a broken line is skipped', () {
    final line = Stroke(const Color(0xFFD0213A), const [Offset(.1, .2)]);
    final back = strokesFrom([
      line.toJson(),
      {'color': 'nope'},
    ]);
    expect(back, hasLength(1));
    expect(back.single.points, line.points);
  });

  test('pairing codes accept a messy paste', () {
    String clean(String text) => PairCodeFormatter()
        .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text))
        .text;
    expect(clean(' ab3-9kq '), 'AB39KQ');
    expect(clean('ab39kqzz'), 'AB39KQ');
  });

  test('pairing errors say what to do', () {
    expect(pairingProblem('Token has expired'), contains('new one'));
    expect(pairingProblem('You are already in a couple'),
        contains('already paired'));
    expect(pairingProblem('SocketException'), contains('connection'));
  });

  test('signing out clears everything personal and nothing else', () {
    for (final key in [
      CacheKeys.activeCoupleId,
      CacheKeys.partnerName,
      CacheKeys.registrationStatus,
      CacheKeys.loveNotes('c'),
      CacheKeys.dropsSeen('c'),
      CacheKeys.nudge('c'),
    ]) {
      expect(CacheKeys.isPersonal(key), isTrue, reason: key);
    }
    expect(CacheKeys.isPersonal(CacheKeys.howSeen), isFalse);
  });
}
