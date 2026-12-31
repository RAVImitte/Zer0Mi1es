import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/features/canvas/presentation/card_back.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/home_view.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/dealt_stack.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/card_hand.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/couple_stage.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/hold_menu.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/talk_strip.dart';
import 'package:zer0mi1es/features/matches/match.dart';
import 'package:zer0mi1es/features/voice_drop/domain/voice_drop.dart';
import 'package:zer0mi1es/features/voice_drop/presentation/voice_player.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/together/touch_provider.dart';

import 'support/home_fixture.dart';
import 'support/world.dart';

Finder card(String label) =>
    find.byWidgetPredicate((w) => w is HandCardFace && w.card.label == label);

Finder choice(String label) =>
    find.byWidgetPredicate((w) => w is ChoiceFace && w.option.label == label);

/// Long enough for a tap to count, for the card to fly, and to be told.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(loadFonts);

  testWidgets('both of you are there, drawn instead of described',
      (tester) async {
    await show(tester, homeView(data: homeData(online: true)),
        overrides: world());
    expect(find.text('Mira'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    for (final words in [
      'Pink dress', 'Olive hoodie', 'Blue jeans', 'Happy', 'Tired', //
    ]) {
      expect(find.text(words), findsNothing);
    }
    // Still said aloud, along with the green light.
    expect(find.bySemanticsLabel(RegExp('Mira.*In the app now.*Happy')),
        findsOneWidget);
    expect(find.text('Both awake'), findsOneWidget);
    await shoot(tester, 'home');
  });

  for (final sky in PartnerScene.values) {
    testWidgets('the line between you stays under the same sky: ${sky.name}',
        (tester) async {
      await show(tester,
          homeView(data: homeData(theirScene: sky, myScene: sky)),
          overrides: world());
      expect(
          find.descendant(
              of: find.byType(CoupleStage), matching: find.byType(CustomPaint)),
          paints
            ..something((method, args) {
              if (method != #drawPath) return false;
              final line = args[0] as Path, paint = args[1] as Paint;
              return paint.style == PaintingStyle.stroke &&
                  paint.color == Colors.white &&
                  paint.strokeWidth == 4 &&
                  line.getBounds().top == 0;
            }));
      await shoot(tester, 'home_same_${sky.name}');
    });
  }

  testWidgets('hold, slide and let go sends exactly one', (tester) async {
    final sent = <String>[];
    await show(
      tester,
      homeView(onSend: (id) async {
        sent.add(id);
        return true;
      }),
      overrides: world(),
    );
    final finger = await tester.startGesture(tester.getCenter(card('Love')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));
    await finger.moveTo(tester.getCenter(choice('Hug')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(sent, isEmpty);
    await shoot(tester, 'home_love');
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await shoot(tester, 'home_flying');
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(sent, ['Hug']);
    expect(find.text('Hug sent to Mira'), findsOneWidget);
    await shoot(tester, 'home_hug');
    await tester.pumpAndSettle();
    expect(find.byType(HoldChoices), findsNothing);
  });

  testWidgets('letting go on nothing sends nothing and stays open',
      (tester) async {
    final sent = <String>[], opened = <String>[];
    await show(
      tester,
      homeView(
        onSend: (id) async {
          sent.add(id);
          return true;
        },
        onOpen: opened.add,
      ),
      overrides: world(),
    );
    await tester.tap(card('Message'));
    await tester.pumpAndSettle();
    expect(choice('Talk'), findsOneWidget);
    expect(choice('Promise'), findsNothing);
    await shoot(tester, 'home_message');
    await tester.tap(choice('Note'));
    await tester.pumpAndSettle();
    expect(opened, ['note']);
    await tester.tap(card('Love'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(180, 200));
    await tester.pumpAndSettle();
    expect(find.byType(HoldChoices), findsNothing);
    expect(sent, isEmpty);
  });

  testWidgets('a promise is under Love, and opens instead of sending',
      (tester) async {
    final sent = <String>[], opened = <String>[];
    await show(
        tester,
        homeView(
            onSend: (id) async {
              sent.add(id);
              return true;
            },
            onOpen: opened.add),
        overrides: world());
    await tester.tap(card('Love'));
    await tester.pumpAndSettle();
    await tester.tap(choice('Promise'));
    await tester.pumpAndSettle();
    expect(opened, ['promise']);
    expect(sent, isEmpty);
  });

  for (final (size, scale) in const [
    (Size(320, 640), 1.0),
    (Size(360, 780), 1.0),
    (Size(360, 780), 1.3),
    (Size(900, 1440), 1.0),
  ]) {
    testWidgets('all choices are cards of one size at $size x$scale',
        (tester) async {
      await show(tester, homeView(),
          overrides: world(), size: size, textScale: scale);
      final cards = <Size>{};
      final words = <double>{}, under = <double>{};
      for (final (from, names) in const [
        ('Love', ['Kiss', 'Hug', 'Sorry', 'Promise']),
        ('Message', ['Note', 'Voice', 'Draw', 'Talk']),
      ]) {
        await tester.tap(card(from));
        await tester.pumpAndSettle();
        for (final name in names) {
          final face = find.ancestor(
              of: find.text(name), matching: find.byType(ChoiceFace));
          final word =
              find.descendant(of: face, matching: find.text(name));
          cards.add(tester.getSize(face));
          words.add(tester.widget<Text>(word).style!.fontSize!);
          under.add((tester.getBottomLeft(face).dy -
                  tester.getBottomLeft(word).dy)
              .roundToDouble());
          // Nothing had to be squeezed on its own.
          final squeezed = find
              .ancestor(of: word, matching: find.byType(FittedBox))
              .first;
          expect(tester.getSize(squeezed).width,
              closeTo(tester.getSize(word).width, 0.1));
        }
        expect(tester.takeException(), isNull);
        expect(cutOff(tester), isEmpty);
        await shoot(tester,
            'choices_${from.toLowerCase()}_${size.width.round()}_$scale');
        await tester.tapAt(Offset(size.width / 2, 200));
        await tester.pumpAndSettle();
      }
      expect(cards, hasLength(1));
      expect(words, hasLength(1));
      expect(under, hasLength(1));
    });
  }

  testWidgets('a kiss that fails to send stops and never says sent',
      (tester) async {
    final answer = Completer<bool>();
    await show(tester, homeView(onSend: (_) => answer.future),
        overrides: world());
    await tester.tap(card('Love'));
    await tester.pumpAndSettle();
    await tester.tap(choice('Kiss'));
    await settle(tester);
    expect(find.text('Kiss sent to Mira'), findsNothing);
    answer.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Kiss sent to Mira'), findsNothing);
  });

  testWidgets('what the partner sends plays out, one after another',
      (tester) async {
    final key = GlobalKey<HomeViewState>();
    await show(tester, homeView(key: key), overrides: world());
    unawaited(
        key.currentState!.receive(AwayDrop(type: 'Kiss', createdAt: morning)));
    unawaited(
        key.currentState!.receive(AwayDrop(type: 'Sorry', createdAt: morning)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Mira kissed you'), findsOneWidget);
    await shoot(tester, 'home_kissed');
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Mira says sorry'), findsOneWidget);
    await shoot(tester, 'home_sorry');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Mira says sorry'), findsNothing);
  });

  testWidgets('tapping a card opens the right thing', (tester) async {
    final opened = <String>[];
    await show(tester, homeView(onOpen: opened.add), overrides: world());
    await tester.tap(card('Question'));
    await tester.pump();
    await tester.tap(card('Us'));
    expect(opened, ['question', 'us']);
  });

  testWidgets('you stand first, your partner second, on every phone',
      (tester) async {
    for (final size in const [Size(360, 780), Size(900, 1440)]) {
      await show(tester, homeView(), overrides: world(), size: size);
      expect(tester.getCenter(find.text('You')).dx, lessThan(size.width / 2));
      expect(
          tester.getCenter(find.text('Mira')).dx, greaterThan(size.width / 2));
    }
  });

  testWidgets('sliding the cards never opens or sends anything',
      (tester) async {
    final did = <String>[];
    await show(
      tester,
      homeView(
        onOpen: did.add,
        onSend: (id) async {
          did.add(id);
          return true;
        },
      ),
      overrides: world(),
    );
    final before = tester.getSize(card('Question')).width;
    // Slowly, starting on Love itself.
    final finger = await tester.startGesture(tester.getCenter(card('Love')));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(10, 1));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 300));
    // The card under the finger grows.
    expect(tester.getSize(card('Question')).width, greaterThan(before * 1.4));
    await shoot(tester, 'home_slid');
    // It leaves the words on the next card alone.
    expect(
        tester.getTopLeft(find.descendant(
            of: card('Photo'), matching: find.text('Photo'))).dx,
        greaterThan(tester.getTopRight(card('Question')).dx - 1));
    await finger.up();
    await tester.pumpAndSettle();
    await tester.fling(card('Outfit'), const Offset(200, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.byType(HoldChoices), findsNothing);
    expect(did, isEmpty);
  });

  testWidgets('a trembling hold on Love sends nothing', (tester) async {
    final sent = <String>[];
    await show(
      tester,
      homeView(onSend: (id) async {
        sent.add(id);
        return true;
      }),
      overrides: world(),
    );
    final finger = await tester.startGesture(tester.getCenter(card('Love')));
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(Offset(i.isEven ? 3 : -3, i.isEven ? -2 : 2));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await finger.up();
    await settle(tester);
    expect(sent, isEmpty);
    expect(find.byType(HoldChoices), findsOneWidget);
  });

  testWidgets('pulling Love up splits it, and the same finger can send',
      (tester) async {
    final sent = <String>[];
    await show(
      tester,
      homeView(onSend: (id) async {
        sent.add(id);
        return true;
      }),
      overrides: world(),
    );
    final finger = await tester.startGesture(tester.getCenter(card('Love')));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(0, -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(choice('Sorry'), findsOneWidget);
    expect(sent, isEmpty);
    await finger.moveTo(tester.getCenter(choice('Sorry')));
    await tester.pump(const Duration(milliseconds: 100));
    await finger.up();
    await settle(tester);
    expect(sent, ['Sorry']);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('flicking a card up opens it, a small nudge does not',
      (tester) async {
    final opened = <String>[];
    await show(tester, homeView(onOpen: opened.add), overrides: world());
    await tester.drag(card('Outfit'), const Offset(4, -30));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    final finger = await tester.startGesture(tester.getCenter(card('Outfit')));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(1, -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await shoot(tester, 'home_flick');
    expect(opened, isEmpty);
    await finger.up();
    await tester.pumpAndSettle();
    expect(opened, ['outfit']);
    await tester.fling(card('Photo'), const Offset(0, -90), 1500);
    await tester.pumpAndSettle();
    expect(opened, ['outfit', 'photo']);
  });

  testWidgets('cards are held like a hand, and words stay uncovered',
      (tester) async {
    final opened = <String>[];
    await show(tester, homeView(onOpen: opened.add),
        overrides: world(), size: const Size(1440, 900));
    const names = ['Love', 'Message', 'Question', 'Photo', 'Outfit', 'Us'];
    for (var i = 0; i < names.length - 1; i++) {
      final words = find.descendant(
          of: card(names[i]), matching: find.text(names[i]));
      // Each lies partly under the next, but its name ends before that.
      expect(tester.getTopRight(card(names[i])).dx,
          greaterThan(tester.getTopLeft(card(names[i + 1])).dx));
      expect(tester.getTopRight(words).dx,
          lessThan(tester.getBottomLeft(card(names[i + 1])).dx + 4));
    }
    await tester.tapAt(Offset(60, tester.getCenter(card('Love')).dy));
    await tester.tapAt(Offset(1380, tester.getCenter(card('Us')).dy));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(find.byType(HoldChoices), findsNothing);
    // The leaning outer cards can be tapped at their corners.
    await tester.tapAt(tester.getTopRight(card('Us')) + const Offset(-14, 14));
    await tester.pumpAndSettle();
    expect(opened, ['us']);
  });

  testWidgets('each stage of the day has its own look', (tester) async {
    const snap = ColoredBox(color: Color(0xFF6BA3D6));
    const other = ColoredBox(color: Color(0xFFE79A5B));
    const stages = <(String, PairState, bool, String, String)>[
      ('turn', PairState.none, false, 'Your turn', 'Your turn'),
      ('locked', PairState.theirs, false, 'Unlock it', 'Your turn'),
      ('waiting', PairState.mine, false, 'Waiting', 'Picked'),
      ('ready', PairState.both, false, 'Open it', 'Both set'),
      ('done', PairState.both, true, 'Done', 'Both set'),
    ];
    for (final (name, pair, opened, words, outfit) in stages) {
      await show(
        tester,
        homeView(
          data: homeData(
            today: TodayStatus(
              question: pair,
              photo: pair,
              outfit: pair,
              questionTurned: opened,
              photoTurned: opened,
            ),
            myPhoto: pair == PairState.mine || pair == PairState.both
                ? snap
                : null,
            theirPhoto: pair == PairState.both ? other : null,
          ),
        ),
        overrides: world(),
      );
      for (final title in const ['Question', 'Photo']) {
        expect(find.descendant(of: card(title), matching: find.text(words)),
            findsOneWidget);
      }
      expect(find.descendant(of: card('Outfit'), matching: find.text(outfit)),
          findsOneWidget);
      // Their photo is never shown on Home before it is opened.
      expect(find.byWidget(other), opened ? findsOneWidget : findsNothing);
      expect(cutOff(tester), isEmpty);
      expect(tester.takeException(), isNull);
      await shoot(tester, 'stage_$name');
    }
  });

  testWidgets('every card is in sight, and photos look like photos',
      (tester) async {
    for (final size in const [Size(320, 640), phone, Size(430, 930)]) {
      await show(
        tester,
        homeView(
          data: homeData(
            myPhoto: const ColoredBox(color: Color(0xFF6BA3D6)),
            theirPhoto: const ColoredBox(color: Color(0xFFE79A5B)),
          ),
        ),
        overrides: world(),
        size: size,
      );
      for (final name in [
        'Love', 'Message', 'Question', 'Photo', 'Outfit', 'Us', //
      ]) {
        final at = tester.getCenter(card(name));
        expect(at.dx, inInclusiveRange(20, size.width - 20));
        expect(at.dy, lessThan(size.height - 24));
      }
      expect(find.byType(CardBack), findsNothing);
      await shoot(tester, 'home_photos_${size.width.round()}');
    }
  });

  for (final (name, a, b) in [
    ('match', FaceMood.happy, 'Happy'),
    ('comfort', FaceMood.sad, 'Sad'),
  ]) {
    testWidgets('matching moods are celebrated: $name', (tester) async {
      final key = GlobalKey<HomeViewState>();
      final match = matchesFor(myMood: b, theirMood: b).single;
      await show(
        tester,
        homeView(
          key: key,
          data: homeData(
              theirMood: b, theirFace: a, myFace: a, matches: [match]),
        ),
        overrides: world(),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('You match today')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text(match.title), findsOneWidget);
      expect(find.text(match.line), findsOneWidget);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'home_$name');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text(match.title), findsNothing);
    });
  }

  for (final size in const [Size(360, 840), Size(360, 780), Size(320, 700)]) {
    testWidgets('no words are cut off on Home at $size', (tester) async {
      await show(
        tester,
        homeView(
          data: homeData(
            partnerName: 'Maximiliana',
            myClothes: const Clothes(Color(0xFF8FB5D4), Color(0xFF4A4E56),
                topKind: TopKind.sweater, bottomKind: BottomKind.trousers),
            theirClothes: const Clothes(Color(0xFF7A3542), Color(0xFF8FB5D4),
                topKind: TopKind.sweater, bottomKind: BottomKind.trousers),
            theirMood: 'Devastated',
            band: 'It’s 12:11 am for Maximiliana',
          ),
        ),
        overrides: world(),
        size: size,
      );
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'home_words_${size.height.round()}');
    });
  }

  testWidgets('a hard day puts a hug first', (tester) async {
    await show(
      tester,
      homeView(
        data: homeData(
          theirMood: 'Devastated',
          theirFace: FaceMood.devastated,
          myFace: FaceMood.excited,
          theirScene: PartnerScene.night,
          note: 'Long day. Call me when you wake up?',
          band: 'It’s 1:11 am for Mira',
        ),
        talk: TalkStrip(
          talk: const TalkSignal(
              id: 't', type: 'call', status: 'pending', fromMe: false),
          partnerName: 'Mira',
          onReply: (_) {},
          onHide: () {},
        ),
      ),
      overrides: world(),
    );
    expect(find.text('Mira wants to call'), findsOneWidget);
    await shoot(tester, 'home_hard');
    await tester.tap(card('Love'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(choice('Hug')).dx,
        lessThan(tester.getCenter(choice('Kiss')).dx));
  });

  testWidgets('wide things in hand stay inside the picture', (tester) async {
    final base = homeData();
    Seat holding(Seat seat, HeldThing thing) => Seat(
          name: seat.name,
          time: seat.time,
          mood: seat.mood,
          face: FaceMood.excited,
          figure: seat.figure.copyWith(
              held: thing, extras: {Extra.scarf, Extra.sunglasses}),
          clothes: seat.clothes,
          dressed: true,
          scene: seat.scene,
        );
    await show(
      tester,
      homeView(
        data: HomeData(
          partnerName: 'Mira',
          partner: holding(base.partner!, HeldThing.laptop),
          me: holding(base.me, HeldThing.guitar),
          cards: base.cards,
        ),
      ),
      overrides: world(),
    );
    expect(tester.takeException(), isNull);
    await shoot(tester, 'home_wide');
  });

  testWidgets('someone never drawn can draw themselves, without nagging',
      (tester) async {
    final opened = <String>[];
    await show(tester,
        homeView(data: homeData(undrawn: true), onOpen: opened.add),
        overrides: world());
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'home_undrawn');
    await tester.tap(find.text('Draw yourself'));
    expect(opened, ['figure']);
    await show(tester, homeView(), overrides: world());
    expect(find.text('Draw yourself'), findsNothing);
  });

  testWidgets('before pairing there is one thing to do', (tester) async {
    var pairs = 0;
    await show(
      tester,
      homeView(
        data: homeData(paired: false, band: null),
        onPair: () => pairs++,
      ),
      overrides: world(paired: false),
    );
    await tester.tap(find.text('Pair with your partner'));
    expect(pairs, 1);
    await shoot(tester, 'home_unpaired');
  });

  testWidgets('both holding means holding hands', (tester) async {
    await show(
      tester,
      homeView(
          data: homeData(touch: const TouchState(mine: true, theirs: true))),
      overrides: world(),
    );
    expect(find.text('Holding hands'), findsOneWidget);
    await shoot(tester, 'home_hands');
  });

  testWidgets('cards that were left are swiped away, notes into the box',
      (tester) async {
    final away = <String>[];
    var all = 0;
    const cards = [
      DealtCard(
          id: 'n', title: 'Note', time: '2:14 am', body: '🌙 Sleep well.',
          keep: true),
      DealtCard(id: 'k', title: 'Kiss × 3', time: '2:15 am'),
    ];
    await show(
      tester,
      homeView(
        overlay: DealtStack(
          title: 'Mira left these while you slept',
          onAway: (card) => away.add(card.id),
          onAllAway: () => all++,
          cards: cards,
        ),
      ),
      overrides: world(),
    );
    await shoot(tester, 'home_away');
    // A small wobble puts it back.
    await tester.drag(find.text('🌙 Sleep well.'), const Offset(30, 10));
    await tester.pumpAndSettle();
    expect(away, isEmpty);
    await tester.fling(
        find.text('🌙 Sleep well.'), const Offset(-160, -20), 1400);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await shoot(tester, 'home_boxing');
    await tester.pumpAndSettle();
    expect(away, ['n']);
    expect(find.text('🌙 Sleep well.'), findsNothing);
    await tester.drag(find.text('Kiss × 3'), const Offset(0, -140));
    await tester.pumpAndSettle();
    expect(away, ['n', 'k']);
    expect(all, 0);
  });

  testWidgets('a voice note comes up with its own play button',
      (tester) async {
    await show(
      tester,
      homeView(
        overlay: DealtStack(
          title: 'From Mira',
          onAway: (_) {},
          cards: [
            DealtCard(
              id: 'v1',
              title: 'Voice note',
              time: '6:02 pm',
              keep: true,
              art: VoiceCard(
                voice: VoiceDrop(
                  id: 'v1',
                  senderId: 'mira',
                  storagePath: 'x',
                  durationMs: 8400,
                  expiresAt: DateTime.now().add(const Duration(hours: 9)),
                ),
              ),
            ),
          ],
        ),
      ),
      overrides: world(),
    );
    expect(find.bySemanticsLabel('Play voice note'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shoot(tester, 'home_voice');
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('large text', phone, 2.0),
    ('tablet', const Size(840, 1100), 1.0),
    ('tablet upright', const Size(900, 1440), 1.0),
    ('tablet sideways', const Size(1440, 900), 1.0),
    ('unfolded phone', const Size(700, 800), 1.0),
  ]) {
    testWidgets('nothing overflows: $name', (tester) async {
      await show(
        tester,
        homeView(
          data: homeData(note: 'I saw a dog that looked exactly like yours.'),
          talk: TalkStrip(
            talk: const TalkSignal(
                id: 't', type: 'video_call', status: 'pending', fromMe: false),
            partnerName: 'Mira',
            onReply: (_) {},
            onHide: () {},
          ),
        ),
        overrides: world(),
        size: size,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      await shoot(tester, 'home_${name.replaceAll(' ', '_')}');
    });
  }

  for (final (name, size) in const [
    ('phone', phone),
    ('tablet', Size(900, 1440)),
  ]) {
    testWidgets('a note stays above a bun that is jumping: $name',
        (tester) async {
      final base = homeData(note: 'Yeah 8', theirMood: 'Excited');
      final data = HomeData(
        partnerName: base.partnerName,
        partner: Seat(
          name: 'Mira',
          time: '8:53 pm',
          mood: 'Excited',
          face: FaceMood.excited,
          figure: base.partner!.figure.copyWith(
            hair: HairStyle.bun,
            headwear: Headwear.bow,
          ),
          clothes: base.partner!.clothes,
          dressed: true,
          scene: PartnerScene.night,
          note: 'Yeah 8',
        ),
        me: base.me,
        cards: base.cards,
        band: base.band,
        header: base.header,
      );
      await show(tester, homeView(data: data), overrides: world(), size: size);
      final stage = tester.widget<CoupleStage>(find.byType(CoupleStage));
      expect(stage.partner!.reach, greaterThanOrEqualTo(276 + 17));
      final note = tester.getBottomLeft(find.text('Yeah 8')).dy -
          tester.getTopLeft(find.byType(CoupleStage)).dy;
      final scale =
          tester.getBottomRight(find.byType(CoupleStage)).dy -
              tester.getTopLeft(find.byType(CoupleStage)).dy;
      final drawn = scale / tester.getSize(find.byType(CoupleStage)).height;
      // The bubble's tail hangs 15 below its words.
      expect(note + 15 * drawn, lessThanOrEqualTo(stage.top * drawn + 1));
      await shoot(tester, 'home_bun_$name');
    });
  }

  for (final size in const [Size(900, 1440), Size(1440, 900)]) {
    testWidgets('a tablet is filled, and holding still sends: $size',
        (tester) async {
      final sent = <String>[];
      await show(
        tester,
        homeView(onSend: (id) async {
          sent.add(id);
          return true;
        }),
        overrides: world(),
        size: size,
      );
      // getRect leaves out scaling, the corners do not.
      Rect onScreen(Finder it) =>
          Rect.fromPoints(tester.getTopLeft(it), tester.getBottomRight(it));
      final stage = onScreen(find.byType(CoupleStage));
      expect(stage.width, greaterThan(size.width * 0.88));
      final first = onScreen(card('Love'));
      final last = onScreen(card('Us'));
      expect(first.left, greaterThan(0));
      expect(last.right, lessThan(size.width));
      // The same space on both sides.
      expect(first.center.dx + last.center.dx, closeTo(size.width, 4));

      final finger = await tester.startGesture(first.center);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 500));
      // Near the edge of the card, where a wrong size would miss.
      final hug = onScreen(choice('Hug'));
      await finger.moveTo(hug.bottomRight - const Offset(9, 9));
      await tester.pump(const Duration(milliseconds: 200));
      await shoot(tester, 'home_love_${size.width.round()}');
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await shoot(tester, 'home_flying_${size.width.round()}');
      await settle(tester);
      expect(sent, ['Hug']);
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('works with animations turned off', (tester) async {
    final sent = <String>[];
    await show(
      tester,
      homeView(onSend: (id) async {
        sent.add(id);
        return true;
      }),
      overrides: world(),
      reduceMotion: true,
    );
    await tester.tap(card('Love'));
    await tester.pump();
    await tester.tap(choice('Kiss'));
    await tester.pump();
    await tester.pump();
    expect(sent, ['Kiss']);
    expect(find.text('Kiss sent to Mira'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
