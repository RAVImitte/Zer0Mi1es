import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/home_copy.dart';
import 'package:zer0mi1es/features/home/presentation/home_view.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/card_hand.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/couple_stage.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/mood_bubbles.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/partner_tags.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/streak_bubble.dart';
import 'package:zer0mi1es/features/pet/pet.dart';
import 'package:zer0mi1es/features/streaks/streak.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';

import 'support/home_fixture.dart';
import 'support/world.dart';

void main() {
  setUpAll(loadFonts);

  const biscuit = Pet(kind: PetKind.dog, name: 'Biscuit', stage: 3, bowl: 5);
  Offset meAt(WidgetTester tester) =>
      tester.getRect(find.byType(CoupleStage)).centerLeft +
      Offset(tester.getSize(find.byType(CoupleStage)).width / 4, 30);
  Offset themAt(WidgetTester tester) =>
      tester.getRect(find.byType(CoupleStage)).centerRight -
      Offset(tester.getSize(find.byType(CoupleStage)).width / 4, -30);

  group('tapping yourself', () {
    for (final (size, scale) in const [
      (Size(320, 640), 1.0),
      (Size(360, 780), 1.0),
      (Size(360, 840), 1.3),
      (Size(900, 1440), 1.0),
      (Size(1440, 900), 1.0),
      (Size(740, 360), 1.0),
    ]) {
      testWidgets('brings out every mood at $size x$scale', (tester) async {
        await show(
          tester,
          homeView(data: homeData(pet: biscuit, note: 'Call me later?')),
          overrides: world(),
          size: size,
          textScale: scale,
        );
        await tester.tapAt(meAt(tester));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(cutOff(tester), isEmpty);
        // Nothing slid up over Home.
        expect(find.byType(BottomSheet), findsNothing);
        final scene = tester.getRect(find.byType(CoupleStage));
        final seen = <Rect>[];
        for (final mood in kMoods) {
          final at = tester.getRect(find.bySemanticsLabel(mood).first);
          expect(scene.inflate(1).contains(at.topLeft), isTrue, reason: mood);
          expect(scene.inflate(1).contains(at.bottomRight), isTrue,
              reason: mood);
          expect(at.width, greaterThanOrEqualTo(48));
          expect(at.height, greaterThanOrEqualTo(48));
          for (final other in seen) {
            expect(at.deflate(1).overlaps(other), isFalse, reason: mood);
          }
          seen.add(at);
        }
        await shoot(tester, 'moods_${size.width.round()}_$scale');
      });
    }

    testWidgets('picking one sets it and puts them away', (tester) async {
      final picked = <String>[];
      await show(tester, homeView(onMood: picked.add), overrides: world());
      await tester.tapAt(meAt(tester));
      await tester.pumpAndSettle();
      expect(find.text('How are you?'), findsOneWidget);
      await tester.tap(find.text('Excited'));
      await tester.pumpAndSettle();
      expect(picked, ['Excited']);
      expect(find.byType(MoodBubbles), findsNothing);
      expect(find.text('How are you?'), findsNothing);
    });

    testWidgets('a second tap, or Back, puts them away', (tester) async {
      final picked = <String>[];
      await show(tester, homeView(onMood: picked.add), overrides: world());
      await tester.tapAt(meAt(tester));
      await tester.pumpAndSettle();
      await tester.tapAt(meAt(tester));
      await tester.pumpAndSettle();
      expect(find.byType(MoodBubbles), findsNothing);
      await tester.tapAt(meAt(tester));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MoodBubbles), findsNothing);
      expect(find.byType(HomeView), findsOneWidget);
      expect(picked, isEmpty);
    });
  });

  group('swiping down on yourself', () {
    testWidgets('says good night, once, when you let go', (tester) async {
      var nights = 0;
      await show(
        tester,
        homeView(
          data: homeData(myScene: PartnerScene.evening),
          onSleep: () => nights++,
        ),
        overrides: world(),
      );
      final finger = await tester.startGesture(meAt(tester));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('Let go for good night'), findsOneWidget);
      expect(nights, 0);
      await shoot(tester, 'pull_night');
      await finger.up();
      await tester.pumpAndSettle();
      expect(nights, 1);
      expect(find.text('Let go for good night'), findsNothing);
      expect(find.byType(MoodBubbles), findsNothing);
    });

    testWidgets('a short one, or one going up, does nothing', (tester) async {
      var nights = 0;
      await show(tester, homeView(onSleep: () => nights++),
          overrides: world());
      await tester.dragFrom(meAt(tester), const Offset(0, 45));
      await tester.pumpAndSettle();
      await tester.dragFrom(meAt(tester), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(nights, 0);
    });

    testWidgets('never works on your partner', (tester) async {
      var nights = 0;
      await show(tester, homeView(onSleep: () => nights++),
          overrides: world());
      await tester.dragFrom(themAt(tester), const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(nights, 0);
    });

    testWidgets('asleep, a swipe up is good morning', (tester) async {
      var mornings = 0;
      await show(
        tester,
        homeView(
          data: homeData(myFace: FaceMood.asleep, myMood: 'Asleep'),
          onSleep: () => mornings++,
        ),
        overrides: world(),
      );
      final finger = await tester.startGesture(meAt(tester));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, 'pull_morning');
      await finger.up();
      await tester.pumpAndSettle();
      expect(mornings, 1);
      await tester.tapAt(meAt(tester));
      await tester.pumpAndSettle();
      expect(find.text('Say good morning'), findsOneWidget);
      await shoot(tester, 'moods_asleep');
    });

    testWidgets('has a button too, for those who cannot swipe',
        (tester) async {
      var nights = 0;
      await show(tester, homeView(onSleep: () => nights++),
          overrides: world());
      await tester.tapAt(meAt(tester));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Say good night'));
      await tester.pumpAndSettle();
      expect(nights, 1);
      expect(find.byType(MoodBubbles), findsNothing);
    });
  });

  group('tapping your partner', () {
    for (final (size, scale) in const [
      (Size(320, 640), 1.0),
      (Size(360, 780), 1.0),
      (Size(360, 840), 1.3),
      (Size(900, 1440), 1.0),
      (Size(1440, 900), 1.0),
    ]) {
      testWidgets('names what you see, in place, at $size x$scale',
          (tester) async {
        await show(
          tester,
          homeView(
            data: homeData(pet: biscuit, theirClothes: mineOn),
          ),
          overrides: world(),
          size: size,
          textScale: scale,
        );
        await tester.tapAt(themAt(tester));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        final tags = [
          for (final words in ['Feeling happy', 'Olive hoodie', 'Blue jeans'])
            tester.getRect(find.text(words)),
        ];
        // From the face down, on your side, and never on each other.
        for (var i = 1; i < tags.length; i++) {
          expect(tags[i].top, greaterThan(tags[i - 1].bottom));
        }
        for (final tag in tags) {
          expect(tag.right, lessThan(size.width / 2));
          expect(tag.left, greaterThan(0));
        }
        expect(cutOff(tester), isEmpty);
        expect(tester.takeException(), isNull);
        await shoot(tester, 'tags_${size.width.round()}_$scale');
        await tester.tapAt(themAt(tester));
        await tester.pumpAndSettle();
        expect(find.byType(PartnerTags), findsNothing);
      });
    }

    testWidgets('a dress is one piece, no outfit says so', (tester) async {
      await show(tester, homeView(), overrides: world());
      await tester.tapAt(themAt(tester));
      await tester.pumpAndSettle();
      expect(find.text('Pink dress'), findsOneWidget);
      expect(find.text('Blue jeans'), findsNothing);
      await show(
        tester,
        homeView(
          key: const ValueKey('undressed'),
          data: homeData(theyDressed: false, theirMood: 'Asleep'),
        ),
        overrides: world(),
      );
      await tester.tapAt(themAt(tester));
      await tester.pumpAndSettle();
      expect(find.text('No outfit yet today'), findsOneWidget);
      expect(find.text('Asleep'), findsOneWidget);
    });

    testWidgets('without movement it is simply there', (tester) async {
      await show(tester, homeView(), overrides: world(), reduceMotion: true);
      await tester.tapAt(themAt(tester));
      await tester.pump();
      expect(find.text('Feeling happy'), findsOneWidget);
      await tester.tapAt(meAt(tester));
      await tester.pump();
      expect(find.byType(PartnerTags), findsNothing);
      expect(find.text('Excited'), findsOneWidget);
    });
  });

  group('days in a row', () {
    test('count back from yesterday', () {
      int row(Set<String> done, {Set<String> together = const {}}) =>
          daysInARow(done, '2027-01-10', together: together);
      expect(row({}), 0);
      expect(row({'2027-01-09'}), 1);
      expect(row({'2027-01-09', '2027-01-08', '2027-01-06'}), 2);
      // Across a new year.
      expect(
          daysInARow({'2027-01-01', '2026-12-31', '2026-12-30'}, '2027-01-02'),
          3);
      // Missing yesterday ends it. Today is counted where it is shown.
      expect(row({'2027-01-08', '2027-01-07'}), 0);
      expect(row({'2027-01-10'}), 0);
    });

    test('days together never break them, and are not made up', () {
      final visit = daysBetween(DateTime(2027, 1, 7), DateTime(2027, 1, 9));
      expect(visit, ['2027-01-07', '2027-01-08', '2027-01-09']);
      expect(
          daysInARow({'2027-01-06', '2027-01-05', '2027-01-08'}, '2027-01-10',
              together: visit.toSet()),
          3);
      expect(daysInARow({}, '2027-01-10', together: visit.toSet()), 0);
    });

    test('today only counts once both are in', () {
      expect(streakNow(4, PairState.mine), (days: 4, today: false));
      expect(streakNow(4, PairState.both), (days: 5, today: true));
      expect(streakNow(0, PairState.both), (days: 1, today: true));
      expect(streakNow(0, PairState.theirs), isNull);
      expect(streakNow(0, null), isNull);
    });

    test('a day needs two people', () {
      expect(
          datesWithBoth([
            {'date': '2027-01-01', 'user_id': 'a'},
            {'date': '2027-01-01', 'user_id': 'b'},
            {'date': '2027-01-02', 'user_id': 'a'},
            {'date': '2027-01-03', 'user_id': 'a'},
            {'date': '2027-01-03', 'user_id': 'a'},
          ]),
          {'2027-01-01'});
    });

    for (final (size, scale) in const [
      (Size(320, 640), 1.0),
      (Size(360, 780), 1.0),
      (Size(360, 840), 1.3),
      (Size(900, 1440), 1.0),
    ]) {
      testWidgets('show on the cards at $size x$scale', (tester) async {
        await show(
          tester,
          homeView(
            data: homeData(
              streaks: const Streaks(question: 6, photo: 128, outfit: 11),
            ),
          ),
          overrides: world(),
          size: size,
          textScale: scale,
        );
        expect(find.byType(StreakBubble), findsNWidgets(3));
        expect(find.text('6'), findsOneWidget);
        expect(find.text('128'), findsOneWidget);
        // Both picked an outfit today, so today is in it.
        expect(find.text('12'), findsOneWidget);
        // Never over the picture's words.
        for (final face in find.byType(HandCardFace).evaluate()) {
          final card = face.widget as HandCardFace;
          if (card.card.streak == null) continue;
          final name = tester.getRect(find.text(card.card.label));
          for (final bubble in find.byType(StreakBubble).evaluate()) {
            final box = bubble.renderObject! as RenderBox;
            expect(
                (box.localToGlobal(Offset.zero) & box.size).overlaps(name),
                isFalse);
          }
        }
        expect(find.bySemanticsLabel(RegExp('Outfit.*12 days in a row')),
            findsOneWidget);
        expect(tester.takeException(), isNull);
        await shoot(tester, 'streaks_${size.width.round()}_$scale');
      });
    }

    testWidgets('nothing to count shows nothing', (tester) async {
      await show(
        tester,
        homeView(
          data: homeData(
            today: const TodayStatus(
              question: PairState.none,
              photo: PairState.mine,
              outfit: PairState.theirs,
            ),
          ),
        ),
        overrides: world(),
      );
      expect(find.byType(StreakBubble), findsNothing);
    });
  });
}
