import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/utils/partner_scene.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/home_view.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/dealt_stack.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/card_hand.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/hold_menu.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/talk_strip.dart';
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

  testWidgets('both of you are there, dressed and named', (tester) async {
    await show(tester, homeView(), overrides: world());
    expect(find.text('Mira'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Pink dress'), findsOneWidget);
    expect(find.text('Olive hoodie'), findsOneWidget);
    expect(find.text('Blue jeans'), findsOneWidget);
    expect(find.text('Both awake'), findsOneWidget);
    await shoot(tester, 'home');
  });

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
    expect(choice('Promise'), findsOneWidget);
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

  testWidgets('tapping each of you opens the right thing', (tester) async {
    final opened = <String>[];
    await show(tester, homeView(onOpen: opened.add), overrides: world());
    await tester.tapAt(const Offset(90, 330));
    await tester.tapAt(const Offset(270, 330));
    await tester.tap(card('Question'));
    await tester.pump();
    await tester.dragFrom(const Offset(300, 690), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await shoot(tester, 'home_slid');
    await tester.tap(card('Us'));
    expect(opened, ['partner', 'me', 'question', 'us']);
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
    final before = tester.getCenter(card('Love')).dx;
    // Slowly, starting on Love itself.
    final finger = await tester.startGesture(tester.getCenter(card('Love')));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-14, 1));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(card('Love')).dx, lessThan(before - 60));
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

  testWidgets('a card out of sight that wants you is one tap away',
      (tester) async {
    await show(
      tester,
      homeView(
        data: homeData(
          today: const TodayStatus(
            question: PairState.mine,
            photo: PairState.mine,
            outfit: PairState.none,
          ),
        ),
      ),
      overrides: world(),
    );
    final tab = find.bySemanticsLabel('Show Outfit, Your turn');
    expect(tab, findsOneWidget);
    await shoot(tester, 'home_tab');
    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(tab, findsNothing);
    expect(tester.getCenter(card('Outfit')).dx, inInclusiveRange(0, 360));
  });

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

  testWidgets('cards left overnight are dealt one at a time', (tester) async {
    var done = false;
    await show(
      tester,
      homeView(
        overlay: DealtStack(
          title: 'Mira left these while you slept',
          doneLabel: 'Done',
          onDone: () => done = true,
          cards: const [
            DealtCard(title: 'Note', time: '2:14 am', body: '🌙 Sleep well.'),
            DealtCard(title: 'Kiss × 3', time: '2:15 am'),
          ],
        ),
      ),
      overrides: world(),
    );
    await shoot(tester, 'home_away');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Kiss × 3'), findsOneWidget);
    await tester.tap(find.text('Done'));
    expect(done, isTrue);
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('large text', phone, 2.0),
    ('tablet', const Size(840, 1100), 1.0),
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
