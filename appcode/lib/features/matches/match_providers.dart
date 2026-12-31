import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/names.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../dates/special_date.dart';
import '../dates/special_date_repository.dart';
import '../home/presentation/providers/couple_state.dart';
import '../today/presentation/providers/ritual_providers.dart';
import 'match.dart';

final matchesProvider = Provider.autoDispose<List<Match>>((ref) {
  final moods = ref.watch(cardMoodProvider);
  final date = ref.watch(todaysDateProvider);
  return [
    if (date != null)
      partyFor(
        date,
        firstName(ref.watch(partnerNameProvider).value),
        ref.watch(nowProvider),
      ),
    ...matchesFor(
    myMood: moods.myMood,
    theirMood: moods.theirMood,
    asleep: moods.iAmAsleep || moods.theyAreAsleep,
    myClothes: ref.watch(myClothesProvider),
    theirClothes: ref.watch(partnerClothesProvider),
    ),
  ];
});

/// What was already celebrated, as "day match". Null until loaded.
final celebratedProvider =
    NotifierProvider<Celebrated, Set<String>?>(Celebrated.new);

class Celebrated extends Notifier<Set<String>?> {
  @override
  Set<String>? build() {
    ref.watch(currentUserIdProvider);
    _load();
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    state = {...?state, ...?prefs.getStringList(CacheKeys.celebrated)};
  }

  Future<void> add(String day, Match match) async {
    // Only today matters, so the list never grows.
    state = {
      for (final one in state ?? const <String>{})
        if (one.startsWith(day)) one,
      '$day ${match.id}',
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(CacheKeys.celebrated, state!.toList());
  }
}
