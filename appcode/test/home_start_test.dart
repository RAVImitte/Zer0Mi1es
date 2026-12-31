import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zer0mi1es/app/splash_screen.dart';
import 'package:zer0mi1es/core/constants/app_constants.dart';
import 'package:zer0mi1es/core/supabase/supabase_providers.dart';
import 'package:zer0mi1es/core/time/clock_provider.dart';
import 'package:zer0mi1es/core/utils/iso_date.dart';
import 'package:zer0mi1es/features/auth/data/supabase_auth_repository.dart';
import 'package:zer0mi1es/features/connection/data/supabase_connection_repository.dart';
import 'package:zer0mi1es/features/connection/domain/connection_repository.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/couple/data/supabase_couple_repository.dart';
import 'package:zer0mi1es/features/daily_photo/domain/daily_photo.dart';
import 'package:zer0mi1es/features/daily_photo/presentation/providers/photo_providers.dart';
import 'package:zer0mi1es/features/daily_question/domain/daily_question_state.dart';
import 'package:zer0mi1es/features/daily_question/presentation/providers/question_providers.dart';
import 'package:zer0mi1es/features/dates/special_date.dart';
import 'package:zer0mi1es/features/dates/special_date_repository.dart';
import 'package:zer0mi1es/features/figure/domain/figure.dart';
import 'package:zer0mi1es/features/home/home_memory.dart';
import 'package:zer0mi1es/features/home/presentation/home_screen.dart';
import 'package:zer0mi1es/features/home/presentation/home_view.dart';
import 'package:zer0mi1es/features/home/presentation/providers/partner_status_provider.dart';
import 'package:zer0mi1es/features/meetings/meeting.dart';
import 'package:zer0mi1es/features/meetings/meeting_repository.dart';
import 'package:zer0mi1es/features/outfit/presentation/providers/outfit_providers.dart';
import 'package:zer0mi1es/features/people/data/people.dart';
import 'package:zer0mi1es/features/pet/pet.dart';
import 'package:zer0mi1es/features/pet/pet_repository.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/together/online_provider.dart';
import 'package:zer0mi1es/features/visit/data/visit_repository.dart';
import 'package:zer0mi1es/features/voice_drop/presentation/providers/voice_providers.dart';

import 'support/fake_client.dart';
import 'support/world.dart';

class _Connection implements ConnectionRepository {
  @override
  Stream<LoveDropMessage> watchLoveDrops(String coupleId) =>
      const Stream.empty();

  @override
  Future<List<AwayDrop>> fetchDropsSince(String id, DateTime since) async =>
      const [];

  @override
  Future<List<LatestLoveNote>> fetchLatestNotes(String coupleId) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server that answers each question only when told to.
class _Slow {
  final couple = StreamController<String?>();
  final people = Completer<People>();
  final status = StreamController<PartnerStatus>();
  final question = StreamController<DailyQuestionState>();
  final photos = StreamController<List<DailyPhoto>>();
  final shared = StreamController<bool>();
  final mine = StreamController<Map<String, dynamic>?>();
  final theirs = StreamController<Map<String, dynamic>?>();
  final plan = Completer<VisitPlan?>();
  final pet = Completer<PetHome>();

  void answer({String theirMood = 'Happy', bool photo = false}) {
    people.complete(_people);
    status.add(PartnerStatus(
        mood: theirMood, myMood: 'Tired', moodAt: _now, myMoodAt: _now));
    question.add(const DailyQuestionState(
        status: QuestionStatus.readyToAnswer, connectionId: 'q1'));
    photos.add(const []);
    shared.add(photo);
    mine.add(null);
    theirs.add(const {
      'top_color': '#EFA3B8',
      'bottom_color': '#3C5680',
      'top_kind': 'dress',
      'bottom_kind': 'jeans',
    });
    plan.complete(null);
    pet.complete(const PetHome());
  }

  List<Override> overrides(String? saved) => [
        clockProvider.overrideWith((ref) => Stream.value(_now)),
        currentUserIdProvider.overrideWithValue('me'),
        authStateProvider.overrideWith((ref) => const Stream.empty()),
        supabaseClientProvider.overrideWithValue(FakeClient()),
        connectionRepositoryProvider.overrideWithValue(_Connection()),
        savedHomeProvider.overrideWithValue(saved),
        activeCoupleIdProvider.overrideWith((ref) => couple.stream),
        partnerNameProvider.overrideWith((ref) => 'Mira Rao'),
        myRoleProvider.overrideWith((ref) => 'bear'),
        partnerRoleProvider.overrideWith((ref) => 'bunny'),
        peopleProvider.overrideWith((ref) => people.future),
        partnerStatusProvider.overrideWith((ref) => status.stream),
        dailyQuestionStateProvider.overrideWith((ref) => question.stream),
        todayPhotosProvider.overrideWith((ref, id) => photos.stream),
        partnerPhotoStatusProvider.overrideWith((ref, id) => shared.stream),
        myOutfitProvider.overrideWith((ref, id) => mine.stream),
        partnerOutfitProvider.overrideWith((ref, id) => theirs.stream),
        visitPlanProvider.overrideWith((ref) => plan.future),
        meetingsProvider.overrideWith((ref) => const []),
        specialDatesProvider.overrideWith((ref) => const []),
        petProvider.overrideWith((ref) => pet.future),
        partnerVoicesProvider.overrideWith((ref) => Stream.value(const [])),
        heardVoicesProvider.overrideWith(FixedHeard.new),
        partnerOnlineProvider.overrideWith(() => FixedOnline(false)),
      ];
}

final _now = DateTime.now();
const _people = People(
  me: Person(id: 'me', name: 'Sam', figure: me),
  partner: Person(id: 'mira', name: 'Mira Rao', figure: mira),
);

HomeMemory _memory({String uid = 'me', DateTime? moodAt}) => HomeMemory(
      uid: uid,
      coupleId: 'c1',
      day: sharedDay(now: _now),
      people: _people,
      status: PartnerStatus(
        mood: 'Sad',
        moodAt: moodAt ?? _now.subtract(const Duration(hours: 2)),
        myMood: 'Excited',
        myMoodAt: _now.subtract(const Duration(hours: 1)),
      ),
      today: const TodayStatus(
        question: PairState.theirs,
        photo: PairState.none,
        outfit: PairState.both,
      ),
      myClothes: mineOn,
      theirClothes: theirsOn,
      photos: const TodayPhotos(),
      plan: (day: _now.add(const Duration(days: 9)), askAfter: null),
      stage: VisitStage.planned,
      dates: [
        SpecialDate(id: 'd', kind: DateKind.anniversary, day: DateTime(2020, 5)),
      ],
      pet: const Pet(kind: PetKind.cat, name: 'Momo', stage: 3, bowl: 6),
    );

void main() {
  setUpAll(loadFonts);

  HomeData? drawn(WidgetTester tester) {
    final view = find.byType(HomeView);
    return view.evaluate().isEmpty ? null : tester.widget<HomeView>(view).data;
  }

  Future<_Slow> start(WidgetTester tester, {String? saved}) async {
    final server = _Slow();
    SharedPreferences.setMockInitialValues({
      CacheKeys.howSeen: true,
      CacheKeys.dropsSeen('c1'): _now.toIso8601String(),
    });
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = phone * 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: server.overrides(saved),
      child: const MaterialApp(home: HomeScreen()),
    ));
    return server;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('a second start shows the real two at once, never stand-ins',
      (tester) async {
    final server = await start(tester, saved: _memory().encode());
    expect(find.byType(OpeningHeart), findsOneWidget);
    server.couple.add('c1');
    var frames = 0;
    while (drawn(tester) == null && frames < 5) {
      await tester.pump(const Duration(milliseconds: 16));
      frames++;
    }
    // The server has still said nothing but which couple this is.
    final data = drawn(tester)!;
    expect(data.partner!.name, 'Mira');
    expect(data.partner!.figure.hair, mira.hair);
    expect(data.partner!.clothes.topKind, TopKind.dress);
    expect(data.partner!.mood, 'Sad');
    expect(data.me.figure.held, me.held);
    expect(data.me.clothes.topKind, TopKind.hoodie);
    expect(data.me.mood, 'Excited');
    expect(data.header, '9 days until you meet');
    expect(data.pet?.name, 'Momo');
    expect([for (final card in data.cards) card.status],
        containsAll(['Unlock it', 'Your turn', 'Both set']));
    expect(data.undrawn, isFalse);

    server.answer(theirMood: 'Happy', photo: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(drawn(tester)!.partner!.mood, 'Happy');
    expect(drawn(tester)!.header, isNull);
    expect(drawn(tester)!.pet, isNull);
    // Taking a visit back must not bring the saved one back for a moment.
    expect(
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)))
            .read(rememberedProvider),
        isNull);
    await close(tester);
  });

  testWidgets('no half-loaded Home on the way to the first one',
      (tester) async {
    final server = await start(tester);
    server.couple.add('c1');
    await tester.pump(const Duration(milliseconds: 100));
    expect(drawn(tester), isNull);
    // Some answers are in. Still not a whole Home.
    server.people.complete(_people);
    server.status.add(const PartnerStatus(mood: 'Happy'));
    server.shared.add(true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(drawn(tester), isNull);
    expect(find.byType(OpeningHeart), findsOneWidget);
    server.photos.add(const []);
    server.question.add(const DailyQuestionState(
        status: QuestionStatus.readyToAnswer, connectionId: 'q1'));
    server.mine.add(null);
    server.theirs.add(null);
    server.plan.complete(null);
    server.pet.complete(const PetHome());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // One more frame to take the faded heart away.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 16));
    expect(drawn(tester)!.partner!.figure.hair, mira.hair);
    expect(find.byType(OpeningHeart), findsNothing);
    // And it is kept for the next start.
    final prefs = await SharedPreferences.getInstance();
    final kept = HomeMemory.decode(prefs.getString(CacheKeys.home))!;
    expect(kept.people.partner!.name, 'Mira Rao');
    expect(kept.today!.photo, PairState.theirs);
    await close(tester);
  });

  testWidgets('a server that never answers does not lock anyone out',
      (tester) async {
    final server = await start(tester);
    // Without knowing the couple it must not ask them to pair.
    await tester.pump(const Duration(seconds: 6));
    expect(drawn(tester), isNull);
    server.couple.add('c1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(drawn(tester), isNotNull);
    await close(tester);
  });

  testWidgets('someone else’s Home is never shown', (tester) async {
    final server = await start(tester, saved: _memory(uid: 'you').encode());
    server.couple.add('c1');
    await tester.pump(const Duration(milliseconds: 100));
    expect(drawn(tester), isNull);
    await close(tester);
  });

  testWidgets('what ran out overnight is not shown again', (tester) async {
    final read = HomeMemory.decode(_memory(
            moodAt: _now.subtract(const Duration(hours: 13)))
        .encode())!;
    final today = read.at(sharedDay(now: _now), _now);
    expect(today.status.mood, isNull);
    expect(today.status.myMood, 'Excited');
    expect(today.today!.question, PairState.theirs);
    final tomorrow = read.at('2999-01-01', _now);
    expect(tomorrow.today, isNull);
    expect(tomorrow.myClothes, isNull);
    expect(tomorrow.photos, isNull);
    expect((tomorrow.pet!.stage, tomorrow.pet!.bowl), (3, 0));
    expect(tomorrow.dates, hasLength(1));
  });

  test('sign-out clears it, and damage is not fatal', () {
    expect(CacheKeys.isPersonal(CacheKeys.home), isTrue);
    expect(HomeMemory.decode('{"uid":1}'), isNull);
    expect(HomeMemory.decode('nope'), isNull);
  });
}
