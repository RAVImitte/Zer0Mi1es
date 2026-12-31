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
import 'package:zer0mi1es/features/home/presentation/home_copy.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/visit/data/visit_repository.dart';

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
    expect(hard.every((o) => o.now), isTrue);
    expect(messageOptions().any((o) => o.now), isFalse,
        reason: 'words are never sent by a slip of the finger');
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
    expect(pairStatus(PairState.theirs, opened: false), 'Your turn');
    expect(pairStatus(PairState.mine, opened: false), 'Waiting');
    expect(pairStatus(PairState.both, opened: false), 'Open it');
    expect(pairStatus(PairState.both, opened: true), 'Done');
    expect(pairStatus(null, opened: false), 'Today');
    expect(['Your turn', 'Open it'].every(asksForYou), isTrue);
    expect(['Waiting', 'Done', 'Picked', 'Today'].any(asksForYou), isFalse);
    const day = TodayStatus(
        question: PairState.both,
        photo: PairState.mine,
        outfit: PairState.theirs);
    expect(outfitStatus(day), 'Your turn', reason: 'only theirs is picked');
    expect(outfitStatus(null), 'Today');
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
