import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/missing.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/time/clock_provider.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../home/home_memory.dart';
import '../today/presentation/providers/ritual_providers.dart';
import '../today/presentation/providers/today_signal.dart';
import 'pet.dart';

final petRepositoryProvider = Provider<PetRepository>(
  (ref) => PetRepository(ref.watch(supabaseClientProvider)),
);

@immutable
class PetHome {
  const PetHome({this.pet, this.ready = true});

  /// Null until they pick one.
  final Pet? pet;

  /// False when this database cannot keep a pet yet.
  final bool ready;
}

/// Looks again whenever either of them may have done something, and at the start
/// of a new day.
final petProvider = FutureProvider<PetHome>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return const PetHome(ready: false);
  ref.watch(sharedDayProvider);
  ref
    ..listen(todaySignalProvider, (_, _) => ref.invalidateSelf())
    ..listen(todayStatusProvider, (before, now) {
      if (before != null && now != null) ref.invalidateSelf();
    });
  return ref.watch(petRepositoryProvider).load();
});

/// The pet as Home shows it, from the first frame.
final knownPetProvider = Provider<Pet?>((ref) {
  final saved = ref.watch(rememberedProvider)?.pet;
  return liveOr(
    ref.watch(petProvider),
    saved == null ? null : PetHome(pet: saved),
    blank: (home) => !home.ready,
  )?.pet;
});

class PetRepository {
  PetRepository(this._client);

  final SupabaseClient _client;

  Future<PetHome> load() async {
    try {
      return PetHome(pet: Pet.fromJson(await _client.rpc('couple_pet')));
    } on PostgrestException catch (e) {
      if (isMissing(e)) return const PetHome(ready: false);
      rethrow;
    }
  }

  /// If the partner picked at the same moment, theirs stays.
  Future<void> bringHome(String coupleId, PetKind kind, String name) =>
      _client.from('couple_pets').upsert(
        {'couple_id': coupleId, 'kind': kind.name, 'name': name},
        onConflict: 'couple_id',
        ignoreDuplicates: true,
      );

  Future<void> change(String coupleId, PetKind kind, String name) => _client
      .from('couple_pets')
      .update({'kind': kind.name, 'name': name})
      .eq('couple_id', coupleId);
}
