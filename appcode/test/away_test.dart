import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zer0mi1es/core/constants/app_constants.dart';
import 'package:zer0mi1es/features/connection/data/supabase_connection_repository.dart';
import 'package:zer0mi1es/features/connection/domain/connection_repository.dart';
import 'package:zer0mi1es/features/connection/domain/love_drop_message.dart';
import 'package:zer0mi1es/features/couple/data/supabase_couple_repository.dart';
import 'package:zer0mi1es/features/home/presentation/providers/home_providers.dart';

class FakeConnection implements ConnectionRepository {
  List<AwayDrop> drops = [];
  DateTime? askedSince;

  @override
  Future<List<AwayDrop>> fetchDropsSince(String id, DateTime since) async {
    askedSince = since;
    return [for (final d in drops) if (d.createdAt.isAfter(since)) d];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final start = DateTime.now().toUtc().subtract(const Duration(hours: 3));

  Future<(ProviderContainer, FakeConnection)> open({DateTime? seen}) async {
    SharedPreferences.setMockInitialValues({
      if (seen != null) CacheKeys.dropsSeen('c1'): seen.toIso8601String(),
    });
    final fake = FakeConnection();
    final box = ProviderContainer(overrides: [
      connectionRepositoryProvider.overrideWithValue(fake),
      activeCoupleIdProvider.overrideWith((ref) => Stream.value('c1')),
    ]);
    addTearDown(box.dispose);
    box.listen(activeCoupleIdProvider, (_, _) {});
    box.listen(awayDropsProvider, (_, _) {});
    await box.read(activeCoupleIdProvider.future);
    return (box, fake);
  }

  test('the first open does not replay old history', () async {
    final (box, fake) = await open();
    fake.drops = [AwayDrop(type: 'Kiss', createdAt: start)];
    await box.read(awayDropsProvider.notifier).check();
    expect(box.read(awayDropsProvider), isEmpty);
  });

  test('cards left while away are dealt once', () async {
    final (box, fake) = await open(seen: start);
    fake.drops = [
      AwayDrop(
          type: 'Hug', createdAt: start.add(const Duration(minutes: 5))),
    ];
    final away = box.read(awayDropsProvider.notifier);
    await away.check();
    expect(box.read(awayDropsProvider).single.type, 'Hug');
    await away.clear();
    await away.check();
    expect(box.read(awayDropsProvider), isEmpty);
  });

  test('a card put away stays away, the rest still come up', () async {
    final (box, fake) = await open(seen: start);
    final note = AwayDrop(
        type: 'Note',
        message: 'Hi',
        createdAt: start.add(const Duration(minutes: 5)));
    fake.drops = [
      note,
      AwayDrop(type: 'Hug', createdAt: start.add(const Duration(minutes: 9))),
    ];
    final away = box.read(awayDropsProvider.notifier);
    await away.check();
    await away.putAway(box.read(awayDropsProvider).first);
    expect(box.read(awayDropsProvider).single.type, 'Hug');
    await away.check();
    expect(box.read(awayDropsProvider).single.type, 'Hug');
  });

  test('closing an old stack does not replay a card already seen live',
      () async {
    final (box, fake) = await open(seen: start);
    final away = box.read(awayDropsProvider.notifier);
    fake.drops = [
      AwayDrop(
          type: 'Hug', createdAt: start.add(const Duration(minutes: 5))),
    ];
    await away.check();
    fake.drops.add(AwayDrop(
        type: 'Kiss', createdAt: start.add(const Duration(minutes: 9))));
    await away.sawLive();
    await away.clear();
    await away.check();
    expect(box.read(awayDropsProvider), isEmpty);
  });
}
