import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zer0mi1es/core/supabase/supabase_providers.dart';
import 'package:zer0mi1es/core/time/clock_provider.dart';
import 'package:zer0mi1es/features/auth/data/supabase_auth_repository.dart';
import 'package:zer0mi1es/features/couple/data/supabase_couple_repository.dart';
import 'package:zer0mi1es/features/daily_photo/data/supabase_photo_repository.dart';
import 'package:zer0mi1es/features/daily_photo/domain/daily_photo.dart';
import 'package:zer0mi1es/features/daily_photo/domain/photo_repository.dart';
import 'package:zer0mi1es/features/daily_question/data/supabase_question_repository.dart';
import 'package:zer0mi1es/features/daily_question/domain/daily_question_state.dart';
import 'package:zer0mi1es/features/home/presentation/home_copy.dart';
import 'package:zer0mi1es/features/daily_question/presentation/providers/question_providers.dart';
import 'package:zer0mi1es/features/today/presentation/providers/ritual_providers.dart';
import 'package:zer0mi1es/features/today/presentation/providers/today_signal.dart';

import 'support/fake_client.dart';

/// The real live-update code, with only the database reply made up.
class Questions extends SupabaseQuestionRepository {
  Questions(super.client);

  bool answered = false;
  bool offline = false;
  int looks = 0;

  @override
  Future<DailyQuestionState> todaysQuestion(String coupleId) async {
    looks++;
    if (offline) throw Exception('offline');
    return DailyQuestionState(
      status: QuestionStatus.readyToAnswer,
      connectionId: 'q1',
      partnerHasAnswered: answered,
    );
  }
}

class Photos implements PhotoRepository {
  bool shared = false;

  @override
  Future<bool> hasPartnerUploadedPhoto(String coupleId) async => shared;

  @override
  Stream<List<DailyPhoto>> watchTodayPhotos(String coupleId) =>
      Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  late FakeClient client;
  late Questions questions;
  late Photos photos;
  late ProviderContainer home;

  Future<void> open(WidgetTester tester) async {
    client = FakeClient();
    questions = Questions(client);
    photos = Photos();
    home = ProviderContainer(overrides: [
      supabaseClientProvider.overrideWithValue(client),
      currentUserIdProvider.overrideWithValue('me'),
      activeCoupleIdProvider.overrideWith((ref) => Stream.value('c1')),
      sharedDayProvider.overrideWithValue('2026-10-14'),
      questionRepositoryProvider.overrideWithValue(questions),
      photoRepositoryProvider.overrideWithValue(photos),
    ]);
    home.listen(dailyQuestionStateProvider, (_, _) {});
    home.listen(todayPhotosPairProvider, (_, _) {});
    await settle(tester);
    expect(home.read(dailyQuestionStateProvider).hasValue, isTrue);
  }

  Future<void> hear(WidgetTester tester, String from) async {
    client.live.heard['added']!({'user_id': from});
    await settle(tester);
  }

  bool answered() =>
      home.read(dailyQuestionStateProvider).value!.partnerHasAnswered;
  bool shared() => home.read(todayPhotosPairProvider).value!.theyShared;

  testWidgets('their answer and photo show up while the app is open',
      (tester) async {
    await open(tester);
    expect((answered(), shared()), (false, false));
    questions.answered = true;
    photos.shared = true;
    // My own message coming back changes nothing.
    await hear(tester, 'me');
    expect((answered(), shared()), (false, false));
    await hear(tester, 'mira');
    expect((answered(), shared()), (true, true));
    home.dispose();
  });

  testWidgets('a lost message is caught within a minute, then it rests',
      (tester) async {
    await open(tester);
    questions.answered = true;
    photos.shared = true;
    await tester.pump(TodaySignal.every);
    await settle(tester);
    expect((answered(), shared()), (true, true));
    final looks = questions.looks;
    await tester.pump(TodaySignal.every * 4);
    expect(questions.looks, looks, reason: 'nothing left to wait for');
    home.dispose();
  });

  testWidgets('coming back to the app looks again', (tester) async {
    await open(tester);
    final binding = tester.binding;
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    questions.answered = true;
    // Nothing is asked while the app is away.
    final looks = questions.looks;
    await tester.pump(TodaySignal.every * 2);
    expect(questions.looks, looks);
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(answered(), isTrue);
    home.dispose();
  });

  testWidgets('going offline keeps what is on screen', (tester) async {
    await open(tester);
    questions.offline = true;
    await hear(tester, 'mira');
    expect(home.read(dailyQuestionStateProvider).hasError, isFalse);
    expect(answered(), isFalse);
    home.dispose();
  });

  testWidgets('only that something was added is sent', (tester) async {
    await open(tester);
    await home.read(todaySignalProvider.notifier).tell();
    final (event, payload) = client.live.told.single;
    expect(event, 'added');
    expect(payload, {'user_id': 'me'});
    home.dispose();
  });

  test('Home speaks up only for the partner', () {
    String? say(PairState a, PairState b, {bool photo = false}) =>
        partnerAdded(a, b, photo: photo, partner: 'Mira');
    expect(say(PairState.none, PairState.theirs),
        'Mira answered. Answer to unlock it');
    expect(say(PairState.none, PairState.theirs, photo: true),
        'Mira added a photo. Add yours to unlock it');
    expect(say(PairState.mine, PairState.both), 'Mira answered too. Take a look');
    expect(say(PairState.none, PairState.mine), isNull);
    expect(say(PairState.theirs, PairState.both), isNull);
    expect(say(PairState.theirs, PairState.theirs), isNull);
    expect(say(PairState.both, PairState.none), isNull);
  });
}
