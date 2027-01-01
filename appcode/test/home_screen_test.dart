import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zer0mi1es/core/constants/app_constants.dart';
import 'package:zer0mi1es/core/supabase/supabase_providers.dart';
import 'package:zer0mi1es/features/connection/data/supabase_connection_repository.dart';
import 'package:zer0mi1es/features/connection/domain/connection_repository.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/home/presentation/home_screen.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/notifications/data/push_notification_service.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/presentation/widgets/couple_stage.dart';
import 'package:zer0mi1es/features/together/touch_provider.dart';
import 'package:zer0mi1es/features/voice_drop/domain/voice_drop.dart';

import 'support/fake_client.dart';
import 'support/world.dart';

class FakeServer implements ConnectionRepository {
  final live = StreamController<LoveDropMessage>.broadcast();
  List<AwayDrop> left = [];
  final moods = <String>[];
  bool offline = false;

  @override
  Future<void> updateMood(String coupleId, String mood) async {
    if (offline) throw Exception('offline');
    moods.add(mood);
  }

  @override
  Stream<LoveDropMessage> watchLoveDrops(String coupleId) => live.stream;

  @override
  Future<List<AwayDrop>> fetchDropsSince(String id, DateTime since) async =>
      [for (final d in left) if (d.createdAt.isAfter(since)) d];

  @override
  Future<List<LatestLoveNote>> fetchLatestNotes(String coupleId) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Notifications as the phone would report them.
class FakePush implements PushNotificationService {
  FakePush({this.opener});

  final String? opener;
  final tapped = StreamController<String>.broadcast();
  int cleared = 0;

  @override
  bool Function() homeInFront = () => false;

  @override
  Stream<String> get taps => tapped.stream;

  @override
  Future<String?> start() async => opener;

  @override
  Future<void> register() async {}

  @override
  Future<void> clearAll() async => cleared++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeTouch extends TouchNotifier {
  @override
  TouchState build() => const TouchState();

  void both(bool down) => state = TouchState(mine: down, theirs: down);
}

void main() {
  setUpAll(loadFonts);
  final hourAgo = DateTime.now().toUtc().subtract(const Duration(hours: 1));

  Future<FakeServer> open(
    WidgetTester tester, {
    List<AwayDrop> left = const [],
    List<VoiceDrop> voices = const [],
    String? mine = 'Tired',
    String? theirs = 'Happy',
    bool guideSeen = true,
    Stream<PartnerStatus>? status,
    FakePush? push,
  }) async {
    final server = FakeServer()..left = left;
    addTearDown(server.live.close);
    final overrides = <Override>[
      ...world(voices: voices),
      supabaseClientProvider.overrideWithValue(FakeClient()),
      connectionRepositoryProvider.overrideWithValue(server),
      touchProvider.overrideWith(FakeTouch.new),
      pushNotificationServiceProvider.overrideWithValue(push ?? FakePush()),
      partnerStatusProvider.overrideWith((ref) =>
          status ?? Stream.value(PartnerStatus(mood: theirs, myMood: mine))),
    ];
    await show(tester, const HomeScreen(), overrides: overrides, prefs: {
      if (guideSeen) CacheKeys.howSeen: true,
      CacheKeys.dropsSeen('c1'):
          hourAgo.subtract(const Duration(hours: 1)).toIso8601String(),
    });
    await tester.pump(const Duration(milliseconds: 1200));
    return server;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('a tapped notification opens what it is about', (tester) async {
    final push = FakePush(opener: 'partner');
    await open(tester, push: push);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Feeling happy'), findsOneWidget);
    expect(push.cleared, 1);
    await close(tester);
  });

  testWidgets('a tap while another page is open leads back Home',
      (tester) async {
    final push = FakePush();
    await open(tester, push: push);
    expect(push.homeInFront(), isTrue);
    final home = tester.element(find.byType(HomeScreen));
    unawaited(showDialog<void>(
        context: home, builder: (_) => const Text('Another page')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Another page'), findsOneWidget);
    expect(push.homeInFront(), isFalse);
    push.tapped.add('home');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Another page'), findsNothing);
    expect(push.homeInFront(), isTrue);
    await close(tester);
    expect(push.tapped.hasListener, isFalse);
  });

  testWidgets('a voice note comes up once, then waits in the box',
      (tester) async {
    await open(tester, voices: [
      VoiceDrop(
        id: 'v9',
        senderId: 'mira',
        storagePath: 'x',
        durationMs: 5000,
        expiresAt: DateTime.now().add(const Duration(hours: 20)),
      ),
    ]);
    expect(find.text('Voice note'), findsOneWidget);
    await tester.fling(find.text('Voice note'), const Offset(-200, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Voice note'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(CacheKeys.boxedVoices), ['v9']);
    // Never played, so the box still says there is something new in it.
    expect(find.bySemanticsLabel('Your box, 1 new voice note'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a note that arrives live comes up, and is not dealt again',
      (tester) async {
    final server = await open(tester);
    server.live.add(LoveDropMessage('Note', 'Miss you',
        emoji: '💌', createdAt: hourAgo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('From Mira'), findsOneWidget);
    await tester.fling(find.text('Note').first, const Offset(0, -200), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('From Mira'), findsNothing);
    // Not over their head either: it is in the box now.
    expect(find.textContaining('Miss you'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(DateTime.parse(prefs.getString(CacheKeys.dropsSeen('c1'))!), hourAgo);
    await close(tester);
  });

  testWidgets('a match waits for the cards, then is celebrated once',
      (tester) async {
    await open(tester, mine: 'Happy', left: [
      AwayDrop(type: 'Kiss', createdAt: hourAgo),
    ]);
    expect(find.text('From Mira'), findsOneWidget);
    expect(find.text('Both happy!'), findsNothing);
    await tester.fling(find.text('Kiss'), const Offset(200, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Both happy!'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(CacheKeys.celebrated)!.single,
        endsWith('mood:Happy'));
    // Its time runs out, then it fades.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Both happy!'), findsNothing);
    await close(tester);
  });

  FakeTouch hands(WidgetTester tester) => ProviderScope.containerOf(
          tester.element(find.byType(HomeScreen)))
      .read(touchProvider.notifier) as FakeTouch;
  FaceMood myFace(WidgetTester tester) =>
      tester.widget<CoupleStage>(find.byType(CoupleStage)).me.mood;

  for (final (mood, face) in [
    ('Sad', FaceMood.sad),
    ('Angry', FaceMood.angry),
    ('Overwhelmed', FaceMood.angry),
    ('Devastated', FaceMood.devastated),
  ]) {
    testWidgets('holding hands calms someone who is $mood, with an undo',
        (tester) async {
      final server = await open(tester, mine: mood);
      expect(myFace(tester), face);

      // A brush is not holding hands.
      hands(tester).both(true);
      await tester.pump(const Duration(milliseconds: 1500));
      hands(tester).both(false);
      await tester.pump(const Duration(seconds: 3));
      expect(server.moods, isEmpty);

      hands(tester).both(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2100));
      await tester.pump(const Duration(milliseconds: 500));
      expect(server.moods, ['Calm']);
      expect(myFace(tester), FaceMood.calm);
      expect(tester.takeException(), isNull);
      expect(cutOff(tester), isEmpty);
      if (mood == 'Sad') await shoot(tester, 'home_calmed');

      hands(tester).both(false);
      await tester.pump();
      await tester.tap(find.text('Undo'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(server.moods, ['Calm', mood]);
      expect(myFace(tester), face);
      await close(tester);
    });
  }

  testWidgets('holding hands leaves other moods alone', (tester) async {
    for (final mood in ['Happy', 'Excited', 'Tired', null]) {
      final server = await open(tester, mine: mood, theirs: 'Sad');
      hands(tester).both(true);
      await tester.pump(const Duration(seconds: 3));
      expect(server.moods, isEmpty, reason: '$mood');
      await close(tester);
    }
  });

  testWidgets('offline, a hard mood stays and nothing claims otherwise',
      (tester) async {
    final server = await open(tester, mine: 'Sad');
    server.offline = true;
    hands(tester).both(true);
    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(myFace(tester), FaceMood.sad);
    expect(find.textContaining('calmed you'), findsNothing);
    expect(find.textContaining('Mood not changed'), findsOneWidget);
    await close(tester);
  });

  testWidgets('you are told when you calmed them down', (tester) async {
    final status = StreamController<PartnerStatus>();
    addTearDown(status.close);
    status.add(const PartnerStatus(mood: 'Angry', myMood: 'Happy'));
    await open(tester, status: status.stream);
    expect(find.text('Helps Mira calm down'), findsOneWidget);
    expect(find.text('You calmed Mira down'), findsNothing);
    hands(tester).both(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2100));
    hands(tester).both(false);
    status.add(const PartnerStatus(mood: 'Calm', myMood: 'Happy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('You calmed Mira down'), findsOneWidget);
    // It grows in, so being there is not yet being readable.
    final words = find.text('You calmed Mira down');
    expect(tester.getBottomRight(words).dx - tester.getTopLeft(words).dx,
        greaterThan(100));
    await shoot(tester, 'home_calmed_them');
    await close(tester);
  });

  testWidgets('calming down alone is not claimed as your doing',
      (tester) async {
    final status = StreamController<PartnerStatus>();
    addTearDown(status.close);
    status.add(const PartnerStatus(mood: 'Sad', myMood: 'Happy'));
    await open(tester, status: status.stream);
    status.add(const PartnerStatus(mood: 'Calm', myMood: 'Happy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Mira feels calmer now'), findsOneWidget);
    expect(find.text('You calmed Mira down'), findsNothing);
    await close(tester);
  });

  for (final type in ['Kiss', 'Hug', 'Sorry']) {
    testWidgets('a $type on a hard day can help, if you say so',
        (tester) async {
      final server = await open(tester, mine: 'Angry');
      expect(find.text('Helps you calm down'), findsOneWidget);
      server.live.add(LoveDropMessage(type, null, createdAt: hourAgo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      // It plays out before anything is asked.
      expect(find.textContaining('help?'), findsNothing);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Did Mira’s ${type.toLowerCase()} help?'),
          findsOneWidget);
      expect(cutOff(tester), isEmpty);
      // Nothing changes until they say so.
      expect(server.moods, isEmpty);
      expect(myFace(tester), FaceMood.angry);
      if (type == 'Hug') await shoot(tester, 'home_hug_helped');
      await tester.tap(find.text('Yes'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(server.moods, ['Calm']);
      expect(myFace(tester), FaceMood.calm);
      await close(tester);
    });
  }

  testWidgets('a hug that waited for you can help too', (tester) async {
    await open(tester,
        mine: 'Sad', left: [AwayDrop(type: 'Hug', createdAt: hourAgo)]);
    await tester.fling(find.text('Hug'), const Offset(200, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Did Mira’s hug help?'), findsOneWidget);
    await close(tester);
  });

  testWidgets('on a good day a hug asks nothing', (tester) async {
    final server = await open(tester, mine: 'Happy', theirs: 'Tired');
    server.live.add(LoveDropMessage('Hug', null, createdAt: hourAgo));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 700));
    }
    expect(find.textContaining('help?'), findsNothing);
    await close(tester);
  });

  testWidgets('swiping down on yourself says good night, with an undo',
      (tester) async {
    await open(tester);
    final finger = await tester.startGesture(const Offset(90, 330));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(myFace(tester), FaceMood.asleep);
    expect(find.text('Undo'), findsOneWidget);
    await shoot(tester, 'night_said');
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(myFace(tester), FaceMood.tired);
    await close(tester);
  });

  testWidgets('you can calm yourself, without scrolling', (tester) async {
    final server = await open(tester, mine: 'Devastated');
    await tester.tapAt(const Offset(90, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('How are you?'), findsOneWidget);
    expect(find.text('Say good night').hitTestable(), findsOneWidget);
    expect(cutOff(tester), isEmpty);
    await shoot(tester, 'moods');
    await tester.tap(find.text('Calm').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(server.moods, ['Calm']);
    expect(myFace(tester), FaceMood.calm);
    await close(tester);
  });

  testWidgets('the guide is swiped through, and does not come back',
      (tester) async {
    await open(tester, guideSeen: false);
    expect(find.text('How Zero Miles works'), findsOneWidget);
    for (final title in [
      'This is you two', 'Tap yourself', 'Flick a card up', 'Send love', //
      'Keep what she sends',
    ]) {
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(cutOff(tester), isEmpty);
      await shoot(tester, 'guide_${title.split(' ').first.toLowerCase()}');
      await tester.fling(find.text(title), const Offset(-200, 0), 1500);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('How Zero Miles works'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(CacheKeys.howSeen), isTrue);
    await close(tester);
  });
}
