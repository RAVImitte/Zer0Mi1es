import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/missing.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/utils/iso_date.dart';
import '../../couple/data/supabase_couple_repository.dart';
import '../../home/home_memory.dart';
import '../../today/presentation/providers/today_signal.dart';

final visitRepositoryProvider = Provider<VisitRepository>(
    (ref) => VisitRepository(ref.watch(supabaseClientProvider)));

/// The planned day, and from when the app may ask how it was.
typedef VisitPlan = ({DateTime day, DateTime? askAfter});

final visitPlanProvider = FutureProvider<VisitPlan?>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return null;
  // The partner may have picked a day while this was open.
  ref.listen(todaySignalProvider, (_, look) {
    if (!look.routine) ref.invalidateSelf();
  });
  return ref.watch(visitRepositoryProvider).load(coupleId);
});

/// The day they next meet, or null when nothing is planned.
final visitDateProvider = FutureProvider<DateTime?>(
    (ref) async => (await ref.watch(visitPlanProvider.future))?.day);

/// The plan as last seen until the server answers.
final knownVisitPlanProvider = Provider<VisitPlan?>((ref) => liveOr<VisitPlan?>(
    ref.watch(visitPlanProvider), ref.watch(rememberedProvider)?.plan,
    blank: (plan) => plan == null));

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
    visitText(ref.watch(knownVisitPlanProvider)?.day, ref.watch(nowProvider)));

class VisitRepository {
  VisitRepository(this._client);

  final SupabaseClient _client;

  Future<VisitPlan?> load(String coupleId) async {
    Future<Map<String, dynamic>?> read(String columns) => _client
        .from('visits')
        .select(columns)
        .eq('couple_id', coupleId)
        .maybeSingle();
    Map<String, dynamic>? row;
    try {
      row = await read('visit_date, ask_after');
    } on PostgrestException catch (e) {
      if (!isMissing(e)) rethrow;
      row = await read('visit_date');
    }
    final day = DateTime.tryParse('${row?['visit_date'] ?? ''}');
    if (day == null) return null;
    return (day: day, askAfter: DateTime.tryParse('${row?['ask_after'] ?? ''}'));
  }

  /// They are still together. Neither phone asks before [day].
  Future<void> askLater(String coupleId, DateTime day) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    await _client.from('visits').update({
      'ask_after': isoDate(day),
      'updated_by': uid,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('couple_id', coupleId);
  }

  Future<void> save(String coupleId, DateTime day) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    final row = {
      'couple_id': coupleId,
      'visit_date': isoDate(day),
      'updated_by': uid,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    try {
      // A new visit starts afresh, however long the last one went on.
      await _client.from('visits').upsert({...row, 'ask_after': null});
    } on PostgrestException catch (e) {
      if (!isMissing(e)) rethrow;
      await _client.from('visits').upsert(row);
    }
  }

  Future<void> clear(String coupleId) =>
      _client.from('visits').delete().eq('couple_id', coupleId);
}
