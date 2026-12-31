import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/features/deck/domain/kept_day.dart';
import 'package:zer0mi1es/features/deck/presentation/deck_screen.dart';
import 'package:zer0mi1es/features/deck/presentation/pile.dart';
import 'package:zer0mi1es/features/meetings/meeting.dart';
import 'package:zer0mi1es/features/meetings/meeting_cards.dart';
import 'package:zer0mi1es/features/pet/pet.dart';
import 'package:zer0mi1es/features/pet/pet_painter.dart';
import 'package:zer0mi1es/features/pet/pet_pose.dart';
import 'package:zer0mi1es/features/us/memory_stack.dart';
import 'package:zer0mi1es/features/us/us_screen.dart';

import 'support/world.dart';

void main() {
  setUpAll(loadFonts);

  final now = DateTime(2027, 3, 20, 9);
  Meeting met(String id, DateTime day, String words) => Meeting(
    id: id,
    metOn: day,
    lastDay: day.add(const Duration(days: 2)),
    mine: MeetingPage(words: words),
    theirs: const MeetingPage(words: 'You, asleep on the train'),
  );
  final meetings = [
    met('m2', DateTime(2027, 3, 6), 'Rain, and one umbrella'),
    met('m1', DateTime(2027, 1, 8), 'Pancakes at 2 am'),
  ];
  final days = [
    for (var i = 1; i <= 12; i++)
      KeptDay(
        date: now.subtract(Duration(days: i)),
        question: 'Question $i, about something small?',
        myAnswer: 'My answer $i',
        partnerAnswer: 'Her answer $i',
      ),
  ];

  group('the memories pile', () {
    for (final (size, scale) in const [
      (Size(320, 640), 1.0),
      (Size(360, 780), 1.0),
      (Size(360, 840), 1.3),
      (Size(900, 1440), 1.0),
    ]) {
      testWidgets('lies last, the newest visit on top, at $size x$scale',
          (tester) async {
        await show(tester, const UsScreen(),
            overrides: world(deck: days, meetings: meetings, now: now),
            size: size,
            textScale: scale);
        await tester.pumpAndSettle();
        expect(find.text('Rain, and one umbrella'), findsOneWidget);
        expect(find.text('Pancakes at 2 am'), findsNothing);
        expect(find.text('See all 14'), findsOneWidget);
        expect(tester.getTopLeft(find.byType(MemoryStack)).dy,
            greaterThan(tester.getBottomLeft(find.text('Stickers')).dy));
        expect(cutOff(tester), isEmpty);
        expect(tester.takeException(), isNull);
        await shoot(tester, 'stack_${size.width.round()}_$scale');
      });
    }

    testWidgets('spreads out from where it lies, and gathers again',
        (tester) async {
      await show(tester, const UsScreen(),
          overrides: world(deck: days, meetings: meetings, now: now));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Rain, and one umbrella'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rain, and one umbrella'));
      await tester.pump();
      for (final (i, ms) in const [80, 100, 120].indexed) {
        await tester.pump(Duration(milliseconds: ms));
        expect(tester.takeException(), isNull);
        await shoot(tester, 'spread_$i');
      }
      await tester.pumpAndSettle();
      expect(find.byType(DeckScreen), findsOneWidget);
      expect(find.byType(FromPile), findsWidgets);
      expect(find.text('Pancakes at 2 am'), findsOneWidget);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'spread_done');
      // Every card can still be tapped where it ended up.
      await tester.tap(find.text('Pancakes at 2 am'), warnIfMissed: true);
      await tester.pumpAndSettle();
      expect(find.byType(MeetingPageScreen), findsOneWidget);
    });

    testWidgets('Back gathers it again', (tester) async {
      await show(tester, const UsScreen(),
          overrides: world(deck: days, meetings: meetings, now: now));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See all 14'));
      await tester.pumpAndSettle();
      expect(find.byType(DeckScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);
      await shoot(tester, 'gather');
      await tester.pumpAndSettle();
      expect(find.byType(DeckScreen), findsNothing);
      expect(find.byType(MemoryStack), findsOneWidget);
    });

    testWidgets('without movement it only fades', (tester) async {
      await show(tester, const UsScreen(),
          overrides: world(deck: days, meetings: meetings, now: now),
          reduceMotion: true);
      await tester.pumpAndSettle();
      await tester.tap(find.text('See all 14'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final early = tester.getTopLeft(find.byType(MeetingTile).first);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(MeetingTile).first), early);
    });

    testWidgets('before any visit, the best day lies on top', (tester) async {
      await show(tester, const UsScreen(),
          overrides: world(deck: days, meetings: const [], now: now));
      await tester.pumpAndSettle();
      expect(find.text('See all 12'), findsOneWidget);
      expect(find.byType(MeetingHero), findsNothing);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'stack_days');
    });

    testWidgets('one memory is a card, not a pile', (tester) async {
      await show(tester, const UsScreen(),
          overrides: world(deck: [days.first], now: now));
      await tester.pumpAndSettle();
      expect(find.textContaining('See all'), findsNothing);
    });

    testWidgets('nothing kept yet says how to start', (tester) async {
      await show(tester, const UsScreen(), overrides: world(now: now));
      await tester.pumpAndSettle();
      expect(find.text('Make your first memory'), findsOneWidget);
    });
  });

  testWidgets('every pet can do everything, at every size', (tester) async {
    for (final kind in PetKind.values) {
      for (var stage = 1; stage <= 5; stage++) {
        await show(
          tester,
          Column(
            children: [
              for (final type in [
                'Kiss', 'Hug', 'Sorry', 'Promise', 'Note', 'Match', 'Comfort',
                'Something new',
              ])
                Expanded(
                  child: Row(
                    children: [
                      for (var p = 0.0; p <= 1.001; p += 0.1)
                        Expanded(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: PetPainter(
                              kind: kind,
                              stage: stage,
                              time: p * 5,
                              pose: petReacts(kind, type, p),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: Row(
                  children: [
                    for (final pose in [
                      petHoldsOn(kind, 1, together: 0, reaching: 1),
                      petHoldsOn(kind, 1, together: 1, reaching: 0),
                      petSleeps,
                    ])
                      Expanded(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: PetPainter(
                            kind: kind,
                            stage: stage,
                            time: 1,
                            pose: pose,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
        expect(tester.takeException(), isNull, reason: '$kind $stage');
      }
    }
    // It ends as it began, so nothing jumps when it is over.
    for (final kind in PetKind.values) {
      for (final type in ['Kiss', 'Hug', 'Sorry', 'Promise', 'Note', 'Match']) {
        final end = petReacts(kind, type, 1);
        expect(end.hop.abs(), lessThan(0.5), reason: '$kind $type');
        expect(end.x.abs(), lessThan(0.5), reason: '$kind $type');
        expect(end.lean.abs(), lessThan(0.02), reason: '$kind $type');
      }
    }
  });
}
