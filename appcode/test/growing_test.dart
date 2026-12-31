import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/time/time_zones.dart';
import 'package:zer0mi1es/core/widgets/deck_button.dart';
import 'package:zer0mi1es/features/box/box_screen.dart';
import 'package:zer0mi1es/features/dates/dates_screen.dart';
import 'package:zer0mi1es/features/dates/dress_up.dart';
import 'package:zer0mi1es/features/dates/special_date.dart';
import 'package:zer0mi1es/features/deck/presentation/deck_screen.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/home_copy.dart';
import 'package:zer0mi1es/features/hours/day_hours.dart';
import 'package:zer0mi1es/features/hours/hours_screen.dart';
import 'package:zer0mi1es/features/meetings/meeting.dart';
import 'package:zer0mi1es/features/meetings/meeting_cards.dart';
import 'package:zer0mi1es/features/pet/pet.dart';
import 'package:zer0mi1es/features/pet/pet_repository.dart';
import 'package:zer0mi1es/features/pet/pet_screen.dart';
import 'package:zer0mi1es/features/us/us_screen.dart';
import 'package:zer0mi1es/features/visit/data/visit_repository.dart';
import 'package:zer0mi1es/features/visit/presentation/visit_screen.dart';
import 'package:zer0mi1es/features/voice_drop/data/supabase_voice_repository.dart';
import 'package:zer0mi1es/features/voice_drop/domain/voice_drop.dart';
import 'package:zer0mi1es/features/voice_drop/presentation/voice_star.dart';

import 'support/home_fixture.dart';
import 'support/world.dart';

const _worth = {
  'question': 2, 'photo': 2, 'outfit': 1, 'love': 1, 'voice': 1, 'sleep': 1, //
};

Pet biscuit({
  PetKind kind = PetKind.dog,
  int stage = 2,
  int points = 46,
  int from = 20,
  int to = 60,
  int bowl = 3,
  int quiet = 0,
  bool together = false,
}) => Pet(
  kind: kind,
  name: 'Biscuit',
  stage: stage,
  points: points,
  from: from,
  to: to,
  bowl: bowl,
  quiet: quiet,
  together: together,
  today: const {
    'question': (mine: true, theirs: true),
    'love': (mine: false, theirs: true),
    'outfit': (mine: true, theirs: false),
  },
  worth: _worth,
);

SpecialDate birthday(int month, int day, {bool mine = false, int year = 2003}) =>
    SpecialDate(
      id: mine ? 'b1' : 'b2',
      kind: DateKind.birthday,
      day: DateTime(year, month, day),
      mine: mine,
    );

final anniversary = SpecialDate(
  id: 'a',
  kind: DateKind.anniversary,
  day: DateTime(2024, 2, 14),
);

VoiceDrop voice({bool starred = false, bool old = false, bool can = true}) =>
    VoiceDrop(
      id: 'v1',
      senderId: 'mira',
      storagePath: 'x',
      durationMs: 8400,
      expiresAt: DateTime.now().add(Duration(hours: old ? -30 : 9)),
      starred: starred,
      canStar: can,
    );

class FakeVoices extends Fake implements VoiceDropRepository {
  final List<bool> stars = [];
  bool fails = false;

  @override
  Future<void> star(VoiceDrop voice, {required bool on}) async {
    if (fails) throw StateError('offline');
    stars.add(on);
  }
}

class FakePets extends Fake implements PetRepository {
  final List<(PetKind, String)> picked = [];

  @override
  Future<void> bringHome(String coupleId, PetKind kind, String name) async =>
      picked.add((kind, name));
}

class FakeVisits extends Fake implements VisitRepository {
  DateTime? later;
  bool cleared = false;

  @override
  Future<void> askLater(String coupleId, DateTime day) async => later = day;

  @override
  Future<void> clear(String coupleId) async => cleared = true;
}

/// Nothing on the page needs scrolling to be seen.
void fitsOnePage(WidgetTester tester) {
  for (final view in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (view.position.axis == Axis.vertical) {
      expect(view.position.maxScrollExtent, 0, reason: 'has to scroll');
    }
  }
}

void main() {
  setUpAll(() async {
    loadTimeZones();
    await loadFonts();
  });

  // The tablet says Calcutta where the phone says Kolkata.
  for (final zone in ['Asia/Kolkata', 'Asia/Calcutta', 'Europe/Kiev', 'UTC']) {
    testWidgets('$zone fills the hours page', (tester) async {
      await show(tester, const HoursScreen(), overrides: world(
        theirZone: zone,
        myHours: const DayHours(wake: 540, sleep: 1350),
        theirHours: const DayHours(wake: 660, sleep: 0),
      ));
      expect(find.textContaining('No time zone'), findsNothing);
      expect(find.textContaining('You’re both'), findsOneWidget);
      expect(find.text('You wake up'), findsOneWidget);
      expect(cutOff(tester), isEmpty);
      if (zone == 'Asia/Calcutta') await shoot(tester, 'hours_calcutta');
    });
  }

  group('when both can talk', () {
    // Eight and a half hours apart, as from New York to Delhi in winter.
    DateTime ahead(DateTime mine) =>
        mine.add(const Duration(hours: 10, minutes: 30));

    test('the usual day of both', () {
      final now = DateTime(2027, 1, 4, 9, 41);
      final found = nextOverlap(now: now, theirTime: ahead)!;
      expect(found.now, isTrue);
      expect(found.free, isFalse);
      expect(whenText(found, now), 'Now, until 12:30 pm');
      expect(hourText(found.theirTo), '11 pm');
    });

    test('later today, with work in between', () {
      final now = DateTime(2027, 1, 4, 10);
      const busy = DayHours(busyFrom: 9 * 60, busyTo: 18 * 60);
      final found = nextOverlap(
        now: now,
        theirTime: (mine) => mine,
        mine: busy,
        theirs: const DayHours(sleep: 22 * 60),
      )!;
      expect(found.free, isTrue);
      expect(whenText(found, now), 'Tonight, 6 to 10 pm');
    });

    test('work only counts on weekdays', () {
      const busy = DayHours(busyFrom: 9 * 60, busyTo: 18 * 60);
      expect(busy.freeAt(DateTime(2027, 1, 1, 12)), isFalse); // Friday
      expect(busy.freeAt(DateTime(2027, 1, 2, 12)), isTrue); // Saturday
    });

    test('a night owl is awake past midnight', () {
      const owl = DayHours(wake: 10 * 60, sleep: 2 * 60);
      expect(owl.awakeAt(DateTime(2027, 1, 1, 1)), isTrue);
      expect(owl.awakeAt(DateTime(2027, 1, 1, 3)), isFalse);
    });

    test('nothing under half an hour counts, and never is allowed', () {
      const early = DayHours(wake: 5 * 60, sleep: 12 * 60);
      const late = DayHours(wake: 12 * 60 - 15, sleep: 23 * 60);
      final now = DateTime(2027, 1, 4, 9);
      expect(
        nextOverlap(
          now: now, theirTime: (at) => at, mine: early, theirs: late),
        isNull,
      );
    });

    test('hours survive saving, and damage falls back', () {
      const hours = DayHours(wake: 420, busyFrom: 540, busyTo: 1020);
      expect(DayHours.fromJson(hours.toJson()), hours);
      expect(DayHours.fromJson({'wake': 9999, 'busy_from': 5}),
          const DayHours());
      expect(DayHours.fromJson(null), isNull);
    });

    test('Home says until when, unless someone is upset or asleep', () {
      String? band({String? mood, bool asleep = false, bool usually = false}) =>
          bandText(
            partner: 'Mira',
            iAmAsleep: false,
            theyAreAsleep: asleep,
            myHour: 10,
            theirHour: 20,
            theirTime: '8:30 pm',
            theirMood: mood,
            free: 'Both free until 11 pm',
            theyUsuallySleep: usually,
          );
      expect(band(), 'Both free until 11 pm');
      expect(band(mood: 'Sad'), 'Helps Mira calm down');
      expect(band(asleep: true), 'Mira is asleep');
      expect(band(usually: true), 'It’s 8:30 pm for Mira');
    });
  });

  group('special dates', () {
    test('come back every year', () {
      final date = birthday(3, 14);
      expect(date.next(DateTime(2027, 1, 1)), DateTime(2027, 3, 14));
      expect(date.next(DateTime(2027, 3, 14, 22)), DateTime(2027, 3, 14));
      expect(date.next(DateTime(2027, 3, 15)), DateTime(2028, 3, 14));
    });

    test('the 29th of February happens every year', () {
      final leap = birthday(2, 29, year: 2004);
      expect(leap.next(DateTime(2027, 1, 1)), DateTime(2027, 2, 28));
      expect(leap.next(DateTime(2028, 1, 1)), DateTime(2028, 2, 29));
    });

    test('Home only changes the day before and on the day', () {
      final date = birthday(3, 14);
      String? on(int day) => headerFor(date, 'Mira', DateTime(2027, 3, day, 9));
      expect(on(12), isNull);
      expect(on(13), 'Mira’s birthday is tomorrow');
      expect(on(14), 'It’s Mira’s birthday!');
      expect(on(15), isNull);
      expect(headerFor(anniversary, 'Mira', DateTime(2027, 2, 14)),
          '3 years together today');
    });

    test('the birthday person gets the hat, the other the balloon', () {
      final hers = birthday(3, 14);
      expect(dressUp(mira, hers, mine: false).headwear, Headwear.party);
      expect(dressUp(me, hers, mine: true).headwear, me.headwear);
      expect(dressUp(me, hers, mine: true).held, HeldThing.balloon);
      expect(dressUp(me, null, mine: true), me);
    });
  });

  group('a visit', () {
    VisitStage at(DateTime now, {DateTime? later, List<Meeting>? kept}) =>
        visitStage(
          visit: DateTime(2027, 1, 8),
          askAfter: later,
          meetings: kept ?? const [],
          now: now,
        );

    test('is asked about the day after, or later when they say so', () {
      expect(at(DateTime(2027, 1, 8, 23)), VisitStage.planned);
      expect(at(DateTime(2027, 1, 9, 8)), VisitStage.ask);
      final later = DateTime(2027, 1, 10);
      expect(at(DateTime(2027, 1, 9, 20), later: later), VisitStage.together);
      expect(at(DateTime(2027, 1, 10, 7), later: later), VisitStage.ask);
      expect(lastDayOf(DateTime(2027, 1, 8), later), DateTime(2027, 1, 9));
      expect(at(DateTime(2027, 4, 1)), VisitStage.none);
    });

    test('stops asking once yours is in, not when only theirs is', () {
      Meeting kept({MeetingPage? mine, MeetingPage? theirs}) => Meeting(
        id: 'm',
        metOn: DateTime(2027, 1, 8),
        lastDay: DateTime(2027, 1, 8),
        mine: mine,
        theirs: theirs,
      );
      const page = MeetingPage(words: 'Pancakes');
      final now = DateTime(2027, 1, 9);
      expect(at(now, kept: [kept(theirs: page)]), VisitStage.ask);
      expect(at(now, kept: [kept(mine: page)]), VisitStage.none);
    });

    test('is never asked about when it cannot be saved', () {
      expect(
        visitStage(
          visit: DateTime(2027, 1, 8),
          askAfter: null,
          meetings: null,
          now: DateTime(2027, 1, 9),
        ),
        VisitStage.none,
      );
    });
  });

  group('the pet', () {
    test('is read from the server, with damage falling back', () {
      final pet = Pet.fromJson({
        'kind': 'cat', 'name': 'Momo', 'stage': 3, 'points': 70, //
        'from': 60, 'to': 120, 'bowl': 5, 'bowl_size': 12, 'uses': 4,
        'quiet': 0, 'together': false,
        'today': {'love': {'mine': true, 'theirs': false}},
        'worth': {'love': 1},
      })!;
      expect(pet.stageText, 'Young cat');
      expect(pet.today['love'], (mine: true, theirs: false));
      expect(pet.mood, PetMood.happy);
      expect(Pet.fromJson({'kind': 'dragon'}), isNull);
      expect(Pet.fromJson(null), isNull);
    });

    test('its mood follows the day', () {
      expect(biscuit(bowl: 0).mood, PetMood.hungry);
      expect(biscuit(bowl: 0, quiet: 3).mood, PetMood.lonely);
      expect(biscuit(bowl: 2).mood, PetMood.content);
      expect(biscuit(bowl: 4).mood, PetMood.happy);
      expect(biscuit(bowl: 0, quiet: 9, together: true).mood, PetMood.happy);
      expect(petLine(biscuit(), 'Mira'), contains('1 more heart '));
    });

    testWidgets('is picked and named together', (tester) async {
      final pets = FakePets();
      await show(tester, const PetScreen(), overrides: [
        ...world(),
        petRepositoryProvider.overrideWithValue(pets),
      ]);
      expect(find.text('Raise one together'), findsOneWidget);
      fitsOnePage(tester);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'pet_pick');
      expect(
        tester.widget<DeckButton>(find.byType(DeckButton)).onPressed, isNull);
      await tester.tap(find.text('Cat'));
      await tester.enterText(find.byType(TextField), 'Momo');
      await tester.pump();
      await tester.tap(find.text('Bring Momo home'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(pets.picked, [(PetKind.cat, 'Momo')]);
    });

    for (final (name, pet) in [
      ('pet_dog', biscuit()),
      ('pet_cat_full', biscuit(
          kind: PetKind.cat, stage: 5, points: 212, from: 200, to: 240,
          bowl: 12)),
      ('pet_tree_lonely', biscuit(
          kind: PetKind.tree, stage: 3, points: 66, from: 60, to: 120,
          bowl: 0, quiet: 4)),
    ]) {
      testWidgets('$name fits on one page', (tester) async {
        await show(tester, const PetScreen(),
            overrides: world(pet: PetHome(pet: pet)));
        fitsOnePage(tester);
        expect(cutOff(tester), isEmpty);
        await shoot(tester, name);
      });
    }

    testWidgets('stands between them on Home', (tester) async {
      String? opened;
      await show(tester,
          homeView(data: homeData(pet: biscuit()), onOpen: (w) => opened = w));
      await tester.tap(find.bySemanticsLabel(RegExp('^Biscuit, Puppy')));
      expect(opened, 'pet');
      await shoot(tester, 'home_pet');
      await show(tester, homeView(data: homeData(pet: biscuit(
          kind: PetKind.tree, stage: 5, points: 210, from: 200, to: 240))));
      await shoot(tester, 'home_pet_tree');
    });
  });

  group('a starred voice note', () {
    Future<FakeVoices> open(WidgetTester tester, VoiceDrop drop) async {
      final voices = FakeVoices();
      await show(tester, const BoxScreen(), overrides: [
        ...world(voices: [drop]),
        voiceRepositoryProvider.overrideWithValue(voices),
      ]);
      return voices;
    }

    testWidgets('is starred with one tap, without any words', (tester) async {
      final voices = await open(tester, voice());
      expect(find.textContaining('Keep'), findsNothing);
      expect(find.textContaining('Gone in'), findsOneWidget);
      // Every filter in one row on a narrow phone.
      expect(tester.getCenter(find.bySemanticsLabel('Starred')).dy,
          closeTo(tester.getCenter(find.text('Notes')).dy, 1));
      await shoot(tester, 'box_star');
      await tester.tap(find.byType(VoiceStar));
      await tester.pump(const Duration(milliseconds: 500));
      expect(voices.stars, [true]);
    });

    testWidgets('says nothing about going away', (tester) async {
      await open(tester, voice(starred: true));
      expect(find.textContaining('Gone in'), findsNothing);
      await shoot(tester, 'box_starred');
    });

    testWidgets('asks before letting an old one go', (tester) async {
      final voices = await open(tester, voice(starred: true, old: true));
      await tester.tap(find.byType(VoiceStar));
      await tester.pumpAndSettle();
      expect(voices.stars, isEmpty);
      await tester.tap(find.text('Let it go'));
      await tester.pumpAndSettle();
      expect(voices.stars, [false]);
    });

    testWidgets('goes back when it could not be saved', (tester) async {
      final voices = await open(tester, voice())..fails = true;
      await tester.tap(find.byType(VoiceStar));
      await tester.pump(const Duration(milliseconds: 500));
      expect(voices.stars, isEmpty);
      expect(tester.widget<StarMark>(find.descendant(
          of: find.byType(VoiceStar), matching: find.byType(StarMark))).on,
          isFalse);
    });

    testWidgets('has no star before the database can save it', (tester) async {
      await open(tester, voice(can: false));
      expect(find.byType(VoiceStar), findsNothing);
    });
  });

  testWidgets('both days on one page', (tester) async {
    await show(tester, const HoursScreen(), overrides: world(
      theirZone: 'Asia/Kolkata',
      myHours: const DayHours(busyFrom: 9 * 60, busyTo: 17 * 60),
      theirHours: const DayHours(wake: 7 * 60),
    ));
    expect(find.text('Ask Mira to talk'), findsOneWidget);
    fitsOnePage(tester);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'hours');
  });

  testWidgets('before either set their hours', (tester) async {
    await show(tester, const HoursScreen(),
        overrides: world(theirZone: 'America/New_York'));
    fitsOnePage(tester);
    await shoot(tester, 'hours_unset');
  });

  testWidgets('dates, and adding one', (tester) async {
    await show(tester, const DatesScreen(), overrides: world(
      now: DateTime(2027, 2, 5, 9, 41),
      dates: [birthday(3, 14), birthday(9, 2, mine: true), anniversary],
    ));
    expect(find.text('9 days'), findsOneWidget);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'dates');
    await tester.tap(find.text('Add a date'));
    await tester.pumpAndSettle();
    // Everything that can only be there once already is.
    expect(find.text('Something else'), findsOneWidget);
    expect(find.text('Your anniversary'), findsWidgets);
  });

  testWidgets('the first date', (tester) async {
    await show(tester, const DatesScreen(), overrides: world());
    expect(find.text('No dates yet'), findsOneWidget);
    await shoot(tester, 'dates_empty');
    await tester.tap(find.text('Add a date'));
    await tester.pumpAndSettle();
    expect(find.text('Mira’s birthday'), findsOneWidget);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'dates_add');
  });

  testWidgets('a birthday on Home', (tester) async {
    final hers = birthday(3, 14);
    await show(tester, homeView(data: homeData(
      header: 'It’s Mira’s birthday!',
      myFestive: dressUp(me, hers, mine: true),
      theirFestive: dressUp(mira, hers, mine: false),
      matches: [partyFor(hers, 'Mira', DateTime(2027, 3, 14))],
      pet: biscuit(kind: PetKind.cat, stage: 4),
    )));
    expect(find.bySemanticsLabel('Happy birthday, Mira!'), findsOneWidget);
    await shoot(tester, 'home_birthday');
  });

  group('the day after a visit', () {
    final visit = DateTime(2027, 1, 8), after = DateTime(2027, 1, 9, 9, 41);

    testWidgets('it asks, and can wait another day', (tester) async {
      final visits = FakeVisits();
      await show(tester, const VisitScreen(), overrides: [
        ...world(visit: visit, now: after),
        visitRepositoryProvider.overrideWithValue(visits),
      ]);
      expect(find.text('How was your visit?'), findsOneWidget);
      fitsOnePage(tester);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'visit_ask');
      await tester.tap(find.text('Still together, ask tomorrow'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(visits.later, DateTime(2027, 1, 10));
    });

    testWidgets('a favourite can be words alone', (tester) async {
      await show(tester, const VisitScreen(),
          overrides: world(visit: visit, now: after));
      await tester.tap(find.text('Add your favourite photo'));
      await tester.pumpAndSettle();
      DeckButton save() => tester.widget<DeckButton>(
          find.widgetWithText(DeckButton, 'Save to our memories'));
      expect(save().onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Pancakes at 2 am');
      await tester.pump();
      expect(save().onPressed, isNotNull);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'visit_form');
    });

    testWidgets('Home asks too', (tester) async {
      await show(tester, homeView(data: homeData(
        header: 'How was your visit?',
        visit: VisitStage.ask,
        pet: biscuit(stage: 1, points: 4, from: 0, to: 20, bowl: 0),
      )));
      expect(find.text('You met!'), findsOneWidget);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'home_ask');
    });

    testWidgets('still together', (tester) async {
      await show(tester, const VisitScreen(), overrides: world(
          visit: visit, now: after, askAfter: DateTime(2027, 1, 10)));
      expect(find.text('Together'), findsWidgets);
      expect(find.text('Still together, ask tomorrow'), findsNothing);
      await shoot(tester, 'visit_together');
    });

    final met = Meeting(
      id: 'm1',
      metOn: visit,
      lastDay: DateTime(2027, 1, 10),
      mine: const MeetingPage(words: 'Pancakes at 2 am'),
      theirs: const MeetingPage(photo: 'x', words: 'You, asleep on the train'),
    );

    testWidgets('then it is the memory on Us', (tester) async {
      await show(tester, const UsScreen(), overrides: world(
          visit: visit, now: DateTime(2027, 1, 12, 9), meetings: [met]));
      expect(find.text('You met!'), findsOneWidget);
      expect(find.text('3 days together'), findsOneWidget);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'us_met');
      await show(tester, const DeckScreen(), overrides: world(
          now: DateTime(2027, 1, 12, 9), meetings: [met]));
      expect(find.text('When you met'), findsOneWidget);
      await shoot(tester, 'deck_met');
      await show(tester, const MeetingPageScreen(id: 'm1'),
          overrides: world(meetings: [met]));
      expect(find.text('Pancakes at 2 am'), findsOneWidget);
      await shoot(tester, 'met_page');
    });
  });

  group('Us', () {
    testWidgets('has room for everything without scrolling', (tester) async {
      await show(tester, const UsScreen(), overrides: world(
        visit: DateTime(2027, 2, 20),
        now: DateTime(2027, 2, 5, 9, 41),
        pet: PetHome(pet: biscuit()),
        dates: [anniversary, birthday(3, 14)],
      ));
      for (final tile in ['Biscuit', 'Dates', 'Promises', 'Stickers']) {
        expect(find.text(tile), findsOneWidget);
      }
      fitsOnePage(tester);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'us_grid');
    });

    testWidgets('hides what the database cannot keep yet', (tester) async {
      await show(tester, const UsScreen(), overrides: world(
          pet: const PetHome(ready: false), dates: null, meetings: null));
      expect(find.text('Dates'), findsNothing);
      expect(find.text('Your pet'), findsNothing);
      expect(find.text('Promises'), findsOneWidget);
    });
  });
}
