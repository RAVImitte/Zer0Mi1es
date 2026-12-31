import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/missing.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/iso_date.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../home/home_memory.dart';
import '../today/presentation/providers/today_signal.dart';
import 'special_date.dart';

final specialDateRepositoryProvider = Provider<SpecialDateRepository>(
  (ref) => SpecialDateRepository(ref.watch(supabaseClientProvider)),
);

/// Null when this database cannot keep them yet.
final specialDatesProvider = FutureProvider<List<SpecialDate>?>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return const [];
  ref.listen(todaySignalProvider, (_, look) {
    if (!look.routine) ref.invalidateSelf();
  });
  return ref.watch(specialDateRepositoryProvider).load(coupleId);
});

/// The dates as last seen until the server answers.
final knownDatesProvider = Provider<List<SpecialDate>?>((ref) => liveOr<List<SpecialDate>?>(
    ref.watch(specialDatesProvider), ref.watch(rememberedProvider)?.dates,
    blank: (dates) => dates == null || dates.isEmpty));

/// The nearest one, however far away.
final nextDateProvider = Provider<SpecialDate?>((ref) {
  final dates = ref.watch(knownDatesProvider) ?? const <SpecialDate>[];
  if (dates.isEmpty) return null;
  return byNext(dates, ref.watch(nowProvider)).first;
});

/// Set only on the day itself.
final todaysDateProvider = Provider<SpecialDate?>((ref) {
  final next = ref.watch(nextDateProvider);
  return next != null && next.daysLeft(ref.watch(nowProvider)) == 0
      ? next
      : null;
});

class SpecialDateRepository {
  SpecialDateRepository(this._client);

  final SupabaseClient _client;

  Future<List<SpecialDate>?> load(String coupleId) async {
    try {
      final rows = await _client
          .from('special_dates')
          .select('id, kind, person_id, title, day')
          .eq('couple_id', coupleId);
      final uid = _client.auth.currentUser?.id;
      return [for (final row in rows) SpecialDate.fromRow(row, uid)];
    } on PostgrestException catch (e) {
      if (isMissing(e)) return null;
      rethrow;
    }
  }

  Future<void> add(
    String coupleId, {
    required DateKind kind,
    required DateTime day,
    String? personId,
    String? title,
  }) => _client.from('special_dates').insert({
    'couple_id': coupleId,
    'kind': kind.name,
    'person_id': personId,
    'title': title,
    'day': isoDate(day),
  });

  Future<void> move(String id, DateTime day) => _client
      .from('special_dates')
      .update({'day': isoDate(day)})
      .eq('id', id);

  Future<void> remove(String id) =>
      _client.from('special_dates').delete().eq('id', id);
}
