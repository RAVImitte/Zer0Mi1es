import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/iso_date.dart';
import '../../couple/data/supabase_couple_repository.dart';

final visitRepositoryProvider = Provider<VisitRepository>(
    (ref) => VisitRepository(ref.watch(supabaseClientProvider)));

/// The day they next meet, or null when nothing is planned.
final visitDateProvider = FutureProvider<DateTime?>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return null;
  return ref.watch(visitRepositoryProvider).load(coupleId);
});

/// Whole days until the visit. Negative once it has passed.
int daysUntil(DateTime visit, DateTime now) =>
    DateTime.utc(visit.year, visit.month, visit.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;

String? visitText(DateTime? visit, DateTime now) {
  if (visit == null) return null;
  return switch (daysUntil(visit, now)) {
    < 0 => null,
    0 => 'You meet today',
    1 => '1 day until you meet',
    final days => '$days days until you meet',
  };
}

final visitTextProvider = Provider<String?>((ref) =>
    visitText(ref.watch(visitDateProvider).value, ref.watch(nowProvider)));

class VisitRepository {
  VisitRepository(this._client);

  final SupabaseClient _client;

  Future<DateTime?> load(String coupleId) async {
    final row = await _client
        .from('visits')
        .select('visit_date')
        .eq('couple_id', coupleId)
        .maybeSingle();
    return DateTime.tryParse('${row?['visit_date'] ?? ''}');
  }

  Future<void> save(String coupleId, DateTime day) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    await _client.from('visits').upsert({
      'couple_id': coupleId,
      'visit_date': isoDate(day),
      'updated_by': uid,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> clear(String coupleId) =>
      _client.from('visits').delete().eq('couple_id', coupleId);
}
