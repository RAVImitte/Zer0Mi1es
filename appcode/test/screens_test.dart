import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/app/splash_screen.dart';
import 'package:zer0mi1es/core/theme/app_colors.dart';
import 'package:zer0mi1es/features/auth/presentation/auth_screen.dart';
import 'package:zer0mi1es/features/auth/presentation/new_password_screen.dart';
import 'package:zer0mi1es/features/auth/presentation/profile_setup_screen.dart';
import 'package:zer0mi1es/features/box/box_screen.dart';
import 'package:zer0mi1es/features/canvas/domain/stroke.dart';
import 'package:zer0mi1es/features/canvas/presentation/card_back.dart';
import 'package:zer0mi1es/features/canvas/presentation/sketchbook_screen.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/couple/presentation/couple_screen.dart';
import 'package:zer0mi1es/features/daily_photo/domain/daily_photo.dart';
import 'package:zer0mi1es/features/deck/domain/kept_day.dart';
import 'package:zer0mi1es/features/deck/presentation/deck_screen.dart';
import 'package:zer0mi1es/features/deck/presentation/memory_cards.dart';
import 'package:zer0mi1es/features/auth/data/supabase_auth_repository.dart';
import 'package:zer0mi1es/features/auth/domain/auth_repository.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/figure/domain/looks.dart';
import 'package:zer0mi1es/features/people/data/people.dart';
import 'package:zer0mi1es/features/figure/presentation/figure_screen.dart';
import 'package:zer0mi1es/features/home/presentation/home_sheets.dart';
import 'package:zer0mi1es/features/promises/data/promise_repository.dart';
import 'package:zer0mi1es/features/promises/presentation/promises_screen.dart';
import 'package:zer0mi1es/features/settings/settings_screen.dart';
import 'package:zer0mi1es/features/stickers/stickers_screen.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/today/presentation/today_screen.dart';
import 'package:zer0mi1es/features/today/presentation/widgets/sealed_card.dart';
import 'package:zer0mi1es/features/today/presentation/widgets/photo_sheets.dart';
import 'package:zer0mi1es/features/today/presentation/widgets/outfit_sheet.dart';
import 'package:zer0mi1es/features/today/presentation/widgets/question_sheets.dart';
import 'package:zer0mi1es/features/us/us_screen.dart';
import 'package:zer0mi1es/features/visit/presentation/countdown_card.dart';
import 'package:zer0mi1es/features/visit/presentation/visit_screen.dart';
import 'package:zer0mi1es/features/voice_drop/presentation/voice_screen.dart';

import 'support/world.dart';

final drawing = [
  Stroke(AppColors.sun, const [
    Offset(.2, .3), Offset(.35, .22), Offset(.5, .3), Offset(.65, .22), //
    Offset(.8, .3),
  ], width: 14),
  Stroke(AppColors.stock, const [
    Offset(.25, .6), Offset(.4, .72), Offset(.6, .72), Offset(.75, .6), //
  ], width: 9),
];

final days = [
  KeptDay(
    date: DateTime(2026, 10, 12),
    question: 'What did you want to be at seven?',
    myAnswer: 'A bus driver. The door button.',
    partnerAnswer: 'An astronaut, but only on weekends.',
    myGuess: 'A vet',
    myClothes: const Clothes(Color(0xFF2A3F5F), Color(0xFFC2AE84)),
    partnerClothes: const Clothes(Color(0xFFD9A8A8), Color(0xFF3C5680)),
  ),
  KeptDay(
    date: DateTime(2026, 10, 9),
    question: 'Which song is stuck in your head?',
    myAnswer: 'The one from the shop.',
    partnerAnswer: 'You know which one.',
  ),
];

final promises = [
  Promise(
      id: '1',
      text: 'One breakfast in bed',
      fromMe: false,
      createdAt: morning),
  Promise(
      id: '2',
      text: 'I’ll do the airport run at 4 am',
      fromMe: true,
      createdAt: morning),
  Promise(
      id: '3',
      text: 'A very long back rub',
      fromMe: true,
      createdAt: morning,
      usedAt: morning),
];

final notes = [
  KeptNote(
      text: 'Call me when you’re home?',
      mine: false,
      emoji: '💌',
      createdAt: DateTime.now().subtract(const Duration(hours: 20))),
  KeptNote(
      text: 'I saw a dog that looked exactly like yours and I nearly cried '
          'in the bakery.',
      mine: true,
      emoji: '🐶',
      createdAt: DateTime.now().subtract(const Duration(days: 3))),
];

final bothPhotos = TodayPhotos(
  mine: DailyPhoto(
      id: 'a', userId: 'me', storagePath: 'c1/a.jpg', createdAt: morning),
  theirs: DailyPhoto(
      id: 'b', userId: 'mira', storagePath: 'c1/b.jpg', createdAt: morning),
  theyShared: true,
);

class FakePeople implements PeopleRepository {
  final saved = <Figure>[];

  @override
  Future<void> saveFigure(Figure figure) async => saved.add(figure);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeProfile implements AuthRepository {
  final saved = <(String, Figure)>[];
  bool offline = false;

  @override
  Future<void> setupProfile(String displayName, Figure figure) async {
    if (offline) throw Exception('offline');
    saved.add((displayName, figure));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadFonts);

  Future<FakeProfile> drawStep(WidgetTester tester,
      {Size size = phone, double textScale = 1, bool offline = false}) async {
    final profile = FakeProfile()..offline = offline;
    await show(tester, const ProfileSetupScreen(),
        overrides: [
          ...world(paired: false),
          authRepositoryProvider.overrideWithValue(profile),
          registrationStatusProvider
              .overrideWith((ref) => Stream.value('signed_up')),
        ],
        size: size,
        textScale: textScale);
    await tester.enterText(find.byType(TextField), 'Sam');
    await tester.pump();
    await tester.ensureVisible(find.text('Next: draw yourself'));
    await tester.tap(find.text('Next: draw yourself'));
    await tester.pumpAndSettle();
    return profile;
  }

  testWidgets('setting up: a name, then a look, saved together',
      (tester) async {
    final profile = await drawStep(tester);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'setup_start');
    // Nothing is guessed: it waits for an answer.
    await tester.tap(find.text('Pick one to start'));
    await tester.pumpAndSettle();
    expect(profile.saved, isEmpty);
    for (final (name, gender) in [
      ('Man', Gender.man),
      ('Just me', Gender.unsaid),
      ('Woman', Gender.woman),
    ]) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(cutOff(tester), isEmpty);
      expect(find.text('That’s me').hitTestable(), findsOneWidget);
      await shoot(tester, 'setup_${gender.name}');
    }
    await tester.tap(find.bySemanticsLabel('Look 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Brown'));
    await tester.pumpAndSettle();
    // Back to the name and here again keeps what was picked.
    await tester.tap(find.byTooltip('Change your name'));
    await tester.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
    await tester.tap(find.text('Next: draw yourself'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('That’s me'));
    await tester.pump();
    expect(profile.saved,
        [('Sam', looksFor(Gender.woman)[2].copyWith(skin: 3))]);
  });

  testWidgets('setting up offline keeps the look and says so', (tester) async {
    final profile = await drawStep(tester, offline: true);
    await tester.tap(find.text('Man'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('That’s me'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not saved'), findsOneWidget);
    profile.offline = false;
    await tester.tap(find.text('That’s me'));
    await tester.pump();
    expect(profile.saved, [('Sam', looksFor(Gender.man).first)]);
  });

  for (final (size, scale) in const [
    (Size(360, 780), 1.0),
    (Size(320, 640), 1.6),
    (Size(900, 1440), 1.0),
  ]) {
    testWidgets('drawing yourself fits at $size x$scale', (tester) async {
      await drawStep(tester, size: size, textScale: scale);
      await tester.ensureVisible(find.text('Woman'));
      await tester.tap(find.text('Woman'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('That’s me').hitTestable(), findsOneWidget);
      if (scale == 1) {
        for (final s in tester
            .stateList<ScrollableState>(find.byType(Scrollable))
            .where((s) => s.position.axis == Axis.vertical)) {
          expect(s.position.maxScrollExtent, 0, reason: 'nothing to scroll');
        }
      }
      await shoot(tester, 'setup_${size.width.round()}_$scale');
    });
  }

  testWidgets('the outfit menu opens with what suits you', (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
              onPressed: () => showOutfitSheet(context),
              child: const Text('open')),
        ),
      ),
      overrides: [
        ...world(myClothes: null),
        myFigureProvider.overrideWithValue(looksFor(Gender.woman).first),
      ],
      size: const Size(360, 840),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Dress').hitTestable(), findsOneWidget);
    expect(find.text('Skirt').hitTestable(), findsOneWidget);
    await shoot(tester, 'sheet_outfit_woman');
  });

  for (final (name, figure, beard) in [
    ('never asked', mira, false),
    ('a woman', mira.copyWith(gender: Gender.woman), false),
    ('a man', me.copyWith(gender: Gender.man), true),
    ('just me', me.copyWith(gender: Gender.unsaid), true),
    ('already bearded', mira.copyWith(beard: true), true),
  ]) {
    testWidgets('a beard is offered when it fits: $name', (tester) async {
      await show(tester, const FigureScreen(), overrides: [
        ...world(now: DateTime(2026, 10, 14, 23)),
        myFigureProvider.overrideWithValue(figure),
      ]);
      await tester.tap(find.text('Face'));
      await tester.pumpAndSettle();
      expect(find.text('Beard'), beard ? findsOneWidget : findsNothing);
      expect(find.text('Glasses'), findsNothing);
      await shoot(tester, 'beard_${name.replaceAll(' ', '_')}');
      if (name == 'never asked') {
        await tester.tap(find.text('Man'));
        await tester.pumpAndSettle();
        expect(find.text('Beard'), findsOneWidget);
        await tester.tap(find.text('Woman'));
        await tester.pumpAndSettle();
        expect(find.text('Beard'), findsNothing);
      }
      await tester.tap(find.text('Extras'));
      await tester.pumpAndSettle();
      expect(find.text('Glasses'), findsOneWidget);
      if (name == 'a woman') await shoot(tester, 'extras_woman');
    });
  }

  for (final bunny in [true, false]) {
    final who = bunny ? 'bunny' : 'bear';
    testWidgets('an older $who account needs no answer first',
        (tester) async {
      await show(tester, const FigureScreen(),
          overrides: world(iAmBunny: bunny));
      // Opens where they can correct it.
      final picked = tester
          .widgetList<ChoiceCard>(find.byType(ChoiceCard))
          .where((card) => card.selected)
          .map((card) => card.label);
      expect(picked, contains(bunny ? 'Woman' : 'Man'));
      expect(find.text('Beard'), bunny ? findsNothing : findsOneWidget);
      await shoot(tester, 'older_$who');
      await show(tester, const PromisesScreen(),
          overrides: world(iAmBunny: bunny));
      expect(find.textContaining(bunny ? 'He holds it' : 'She holds it'),
          findsOneWidget);
    });
  }

  const mens = {
    'Hair': ['Short', 'Quiff', 'Fade', 'Spiky', 'Messy', 'Buzz cut'],
    'Hats': ['Flipped cap', 'Turban'],
    'Extras': ['Chain'],
  };
  const womens = {
    'Hair': ['Long', 'Locs', 'Bob', 'Bun', 'Ponytail', 'Braids', 'Pigtails', 'Pixie'],
    'Hats': ['Bow', 'Flower', 'Cat ears', 'Hairband', 'Sun hat', 'Tiara'],
    'Extras': ['Earrings', 'Necklace', 'Bracelet', 'Bag'],
  };
  for (final gender in Gender.values) {
    testWidgets('hair, hats and extras offered to ${gender.name}',
        (tester) async {
      await show(tester, const FigureScreen(), overrides: [
        ...world(),
        myFigureProvider.overrideWithValue(looksFor(gender).first),
      ]);
      for (final tab in mens.keys) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        for (final name in mens[tab]!) {
          expect(find.text(name, skipOffstage: false),
              gender == Gender.woman ? findsNothing : findsOneWidget,
              reason: name);
        }
        for (final name in womens[tab]!) {
          expect(find.text(name, skipOffstage: false),
              gender == Gender.man ? findsNothing : findsOneWidget,
              reason: name);
        }
        expect(tester.takeException(), isNull);
        expect(cutOff(tester), isEmpty);
        await shoot(tester, 'offer_${gender.name}_${tab.toLowerCase()}');
      }
    });
  }

  testWidgets('what someone already wears can be taken off', (tester) async {
    await show(tester, const FigureScreen(), overrides: [
      ...world(),
      myFigureProvider.overrideWithValue(
          looksFor(Gender.man).first.copyWith(extras: {Extra.earrings})),
    ]);
    await tester.tap(find.text('Extras'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Earrings'));
    await tester.pumpAndSettle();
    expect(find.text('Earrings'), findsOneWidget);
  });

  group('gender is asked once', () {
    Future<FakePeople> open(WidgetTester tester, Gender? saved) async {
      final people = FakePeople();
      await show(tester, const FigureScreen(), overrides: [
        for (final one in world(savedGender: saved)) one,
        peopleRepositoryProvider.overrideWithValue(people),
      ]);
      await tester.tap(find.text('Face'));
      await tester.pumpAndSettle();
      return people;
    }

    for (final gender in Gender.values) {
      testWidgets('${gender.name} cannot be changed once saved',
          (tester) async {
        final people = await open(tester, gender);
        expect(find.text('Draw me as'), findsNothing);
        for (final name in genderNames.values) {
          expect(find.text(name), findsNothing);
        }
        if (gender == Gender.man) await shoot(tester, 'locked_man');
        await tester.tap(find.bySemanticsLabel('Deep'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save your figure'));
        await tester.pump();
        expect(people.saved.single.gender, gender);
      });
    }

    testWidgets('a guess is not saved as an answer', (tester) async {
      final people = await open(tester, null);
      expect(find.text('You can’t change this later'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Deep'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save your figure'));
      await tester.pump();
      expect(people.saved.single.gender, isNull);
      expect(people.saved.single.skin, 4);
    });

    testWidgets('picking it, even the guessed one, saves it', (tester) async {
      final people = await open(tester, null);
      await tester.tap(find.text('Man'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save your figure'));
      await tester.pump();
      expect(people.saved.single.gender, Gender.man);
    });
  });

  testWidgets('the outfit menu for a man has no dress or skirt',
      (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
              onPressed: () => showOutfitSheet(context),
              child: const Text('open')),
        ),
      ),
      overrides: [
        ...world(myClothes: null),
        myFigureProvider.overrideWithValue(looksFor(Gender.man).first),
      ],
      size: const Size(1000, 900),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('T-shirt'), const Offset(-900, 0));
    await tester.pumpAndSettle();
    expect(find.text('Tank top'), findsOneWidget);
    expect(find.text('Dress'), findsNothing);
    expect(find.text('Skirt'), findsNothing);
    await shoot(tester, 'sheet_outfit_man');
  });

  testWidgets('a promise is written the way the partner chose',
      (tester) async {
    await show(tester, const PromisesScreen(), overrides: [
      ...world(),
      partnerPronounsProvider.overrideWithValue(Pronouns.she),
    ]);
    expect(find.textContaining('She holds it until she wants it.'),
        findsOneWidget);
  });

  testWidgets('today’s photos are photos, never the drawing', (tester) async {
    await show(tester, const PhotoScreen(),
        overrides: world(photos: bothPhotos, back: drawing));
    expect(find.byType(PhotoFace), findsNWidgets(2));
    expect(find.byType(CardBack), findsNothing);
    expect(find.text('Turn them over'), findsNothing);
  });

  final screens = <String, (Widget, List<Override>)>{
    'splash': (const SplashScreen(), world()),
    'sign_in': (const AuthScreen(), world(paired: false)),
    'new_password': (const NewPasswordScreen(), world(paired: false)),
    'name': (const ProfileSetupScreen(), world(paired: false)),
    'pair': (const CoupleScreen(), world(paired: false)),
    'question': (const QuestionScreen(), world(back: drawing)),
    'photo': (const PhotoScreen(), world(back: drawing)),
    'question_turned': (
      const QuestionScreen(),
      world(today: answered, turned: {'question:q1'}, back: drawing)
    ),
    'photo_both': (const PhotoScreen(), world(photos: bothPhotos)),
    'box': (const BoxScreen(), world(notes: notes)),
    'box_empty': (const BoxScreen(), world()),
    'stickers': (
      const StickersScreen(),
      world(deck: days, promises: promises)
    ),
    'stickers_none': (const StickersScreen(), world()),
    'sketchbook_empty': (const SketchbookScreen(), world()),
    'voice': (const VoiceScreen(), world()),
    'us': (
      const UsScreen(),
      world(
          deck: days,
          promises: promises,
          visit: DateTime(2026, 11, 6),
          back: drawing)
    ),
    'deck': (const DeckScreen(), world(deck: days, back: drawing)),
    'deck_empty': (const DeckScreen(), world()),
    'promises': (const PromisesScreen(), world(promises: promises)),
    'promises_empty': (const PromisesScreen(), world()),
    'visit': (const VisitScreen(), world(visit: DateTime(2026, 11, 6))),
    'visit_empty': (const VisitScreen(), world()),
    'figure': (const FigureScreen(), world()),
    'settings': (const SettingsScreen(), world()),
  };

  for (final MapEntry(key: name, value: (screen, overrides))
      in screens.entries) {
    testWidgets('$name fits a phone', (tester) async {
      await show(tester, screen, overrides: overrides);
      expect(tester.takeException(), isNull);
      if (!name.startsWith('question_turned')) {
        expect(cutOff(tester), isEmpty);
      }
      await shoot(tester, name);
      if (name == 'figure') {
        for (final group in ['Face', 'Hats', 'Extras', 'Holding']) {
          await tester.tap(find.text(group));
          await tester.pumpAndSettle();
          expect(find.text('Save your figure').hitTestable(), findsOneWidget);
          await shoot(tester, 'figure_${group.toLowerCase()}');
        }
      }
    });
    testWidgets('$name fits a small phone with large text', (tester) async {
      await show(tester, screen,
          overrides: overrides, size: const Size(320, 640), textScale: 1.6);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('what you said comes before what they said', (tester) async {
    await show(tester, DayPage(day: days.first, partner: 'Mira'),
        overrides: world());
    expect(tester.getTopLeft(find.text(days.first.myAnswer)).dy,
        lessThan(tester.getTopLeft(find.text(days.first.partnerAnswer)).dy));
    await show(tester, const QuestionScreen(),
        overrides: world());
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('You')).dx,
        lessThan(tester.getTopLeft(find.text('Mira')).dx));
  });

  testWidgets('a surprise opens a whole day, then another', (tester) async {
    await show(tester, const DeckScreen(), overrides: world(deck: days));
    await tester.tap(find.text('Surprise us with a day'));
    await tester.pumpAndSettle();
    final first = tester.widget<DayDetails>(find.byType(DayDetails)).day;
    await tester.tap(find.text('Another one'));
    await tester.pumpAndSettle();
    final next = tester.widget<DayDetails>(find.byType(DayDetails)).day;
    expect(next.date, isNot(first.date));
    await shoot(tester, 'deck_drawn');
  });

  final pictured = KeptDay(
    date: DateTime(2026, 9, 14),
    question: 'What made you laugh today?',
    myAnswer: 'You, on the phone.',
    partnerAnswer: 'The dog in the bakery.',
    myPhoto: 'c1/a.jpg',
    partnerPhoto: 'c1/b.jpg',
  );

  for (final (name, visit, deck) in [
    ('far', DateTime(2026, 11, 6), [...days, pictured]),
    ('week', DateTime(2026, 10, 19), days),
    ('tomorrow', DateTime(2026, 10, 15), days),
    ('today', DateTime(2026, 10, 14), [pictured]),
    ('none', null, const <KeptDay>[]),
  ]) {
    testWidgets('everything on Us is in sight: $name', (tester) async {
      await show(tester, const UsScreen(),
          overrides: world(deck: deck, promises: promises, visit: visit),
          size: const Size(360, 720));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(cutOff(tester), isEmpty);
      for (final keep in ['Your pet', 'Dates', 'Promises', 'Stickers']) {
        expect(tester.getBottomLeft(find.text(keep)).dy, lessThan(690));
      }
      await shoot(tester, 'us_$name');
    });
  }

  for (final (device, size) in const [
    ('flip', Size(360, 840)),
    ('tablet', Size(900, 1440)),
  ]) {
    for (final left in const [40, 21, 7, 3]) {
      testWidgets('the same distance on every screen: $left on $device',
          (tester) async {
        await show(tester, const VisitScreen(),
            overrides: world(visit: DateTime(2026, 10, 14 + left)),
            size: size);
        await tester.pumpAndSettle();
        final card = tester.getSize(find.byType(CountdownCard));
        // One shape, so nothing inside can shift between devices.
        expect(card.height / card.width, closeTo(0.86, 0.001));
        expect(cutOff(tester), isEmpty);
        await shoot(tester, 'gap_${left}_$device');
      });
    }
  }

  testWidgets('many memories stay smooth: only what is seen is built',
      (tester) async {
    final many = [
      for (var i = 1; i <= 300; i++)
        KeptDay(
          date: DateTime(2026, 10, 13).subtract(Duration(days: i)),
          question: 'Question $i, about something small?',
          myAnswer: 'a',
          partnerAnswer: 'b',
          myPhoto: i % 3 == 0 ? 'c1/a$i.jpg' : null,
          partnerPhoto: i % 3 == 0 ? 'c1/b$i.jpg' : null,
        ),
    ];
    await show(tester, const DeckScreen(), overrides: world(deck: many));
    await tester.pumpAndSettle();
    expect(find.text('300 memories'), findsOneWidget);
    expect(find.byType(MemoryTile, skipOffstage: false).evaluate().length,
        lessThan(24));
    expect(find.text('Surprise us with a day').hitTestable(), findsOneWidget);
    await shoot(tester, 'deck_many');
  });

  testWidgets('their answer is locked, and answering unlocks it',
      (tester) async {
    await show(tester, const QuestionScreen(), overrides: world());
    expect(find.byType(SealedCard), findsOneWidget);
    expect(find.byType(CardBack), findsNothing);
    expect(find.text('Locked until yours is in'), findsOneWidget);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'locked_answer');
    // The lock is a way in, not a dead end.
    await tester.tap(find.byType(SealedCard));
    await tester.pumpAndSettle();
    expect(find.text('Save your answer'), findsOneWidget);
  });

  testWidgets('both answered: both are simply there', (tester) async {
    await show(tester, const QuestionScreen(),
        overrides: world(today: answered));
    await tester.pumpAndSettle();
    expect(find.text(answered.myAnswer!), findsOneWidget);
    expect(find.text(answered.partnerAnswer!), findsOneWidget);
    expect(find.text('Turn them over'), findsNothing);
    expect(find.byType(SealedCard), findsNothing);
  });

  testWidgets('their photo is locked until yours is in', (tester) async {
    await show(tester, const PhotoScreen(), overrides: world());
    expect(find.byType(SealedCard), findsOneWidget);
    expect(find.text('Add yours to unlock'), findsOneWidget);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'locked_photo');
  });

  for (final (name, open) in <(String, void Function(BuildContext))>[
    ('sheet_note', (c) => writeNote(c, 'Mira', onSend: (_) async => false)),
    ('sheet_talk', (c) => askToTalk(c, 'Mira')),
    ('sheet_outfit', showOutfitSheet),
  ]) {
    testWidgets('$name opens and fits', (tester) async {
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                  onPressed: () => open(context), child: const Text('open')),
            ),
          ),
        ),
        overrides: world(),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shoot(tester, name);
    });
  }

  Future<void> openSheet(
    WidgetTester tester,
    void Function(BuildContext) open, {
    Size size = const Size(360, 840),
    double keyboard = 0,
    Gender? savedGender,
  }) async {
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
              onPressed: () => open(context), child: const Text('open')),
        ),
      ),
      overrides: world(savedGender: savedGender),
      size: size,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    if (keyboard > 0) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
      await tester.pumpAndSettle();
    }
  }

  /// How far the page itself can still scroll down.
  double leftToScroll(WidgetTester tester) => [
        0.0,
        for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable)))
          if (s.position.axis == Axis.vertical &&
              s.context.findAncestorWidgetOfExactType<TextField>() == null)
            s.position.maxScrollExtent,
      ].reduce((a, b) => a > b ? a : b);

  for (final size in const [Size(360, 840), Size(360, 780)]) {
    testWidgets('the whole outfit picker fits at $size', (tester) async {
      await openSheet(tester, showOutfitSheet,
          size: size, savedGender: Gender.woman);
      expect(leftToScroll(tester), 0);
      expect(cutOff(tester), isEmpty);
      expect(find.text('Wear this today').hitTestable(), findsOneWidget);
      await shoot(tester, 'sheet_outfit_${size.height.round()}');
      final saveAt = tester.getCenter(find.text('Wear this today'));
      await tester.drag(find.text('Hoodie'), const Offset(900, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dress'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Wear this today')), saveAt,
          reason: 'nothing jumps when a dress hides the bottoms');
      await shoot(tester, 'sheet_dress');
    });
  }

  for (final (name, save, open) in <(String, String, void Function(BuildContext))>[
    (
      'answer',
      'Save your answer',
      (c) => showAnswerSheet(c, question, 'Mira')
    ),
    (
      'note',
      'Send note',
      (c) => writeNote(c, 'Mira', onSend: (_) async => true)
    ),
  ]) {
    testWidgets('$name: save stays above the keyboard', (tester) async {
      await openSheet(tester, open, keyboard: 320);
      expect(find.text(save).hitTestable(), findsOneWidget);
      expect(leftToScroll(tester), 0);
      await shoot(tester, 'typing_$name');
    });
    testWidgets('$name: save stays above the keyboard on a small phone',
        (tester) async {
      await openSheet(tester, open, size: const Size(320, 568), keyboard: 260);
      expect(tester.takeException(), isNull);
      expect(find.text(save).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('a note that fails to send keeps the words', (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                writeNote(context, 'Mira', onSend: (_) async => false),
            child: const Text('open'),
          ),
        ),
      ),
      overrides: world(),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Miss you');
    await tester.pump();
    await tester.ensureVisible(find.text('Send note'));
    await tester.tap(find.text('Send note'));
    await tester.pumpAndSettle();
    expect(find.text('Miss you'), findsOneWidget);
    expect(find.textContaining('Not sent.'), findsOneWidget);
  });
}
