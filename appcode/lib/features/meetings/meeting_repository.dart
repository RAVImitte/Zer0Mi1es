import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/missing.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/time/clock_provider.dart';
import '../../core/utils/iso_date.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../home/home_memory.dart';
import '../today/presentation/providers/today_signal.dart';
import '../visit/data/visit_repository.dart';
import 'meeting.dart';

final meetingRepositoryProvider = Provider<MeetingRepository>(
  (ref) => MeetingRepository(ref.watch(supabaseClientProvider)),
);

/// Every time they met, newest first. Null when this database cannot keep them
/// yet.
final meetingsProvider = FutureProvider<List<Meeting>?>((ref) async {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (coupleId == null) return const [];
  ref.listen(todaySignalProvider, (_, look) {
    if (!look.routine) ref.invalidateSelf();
  });
  return ref.watch(meetingRepositoryProvider).load(coupleId);
});

final visitStageProvider = Provider<VisitStage>((ref) {
  final plan = ref.watch(knownVisitPlanProvider);
  final saved = ref.watch(rememberedProvider)?.stage;
  // Whether to ask depends on what they already kept.
  if (saved != null && !ref.watch(meetingsProvider).hasValue) return saved;
  return visitStage(
    visit: plan?.day,
    askAfter: plan?.askAfter,
    meetings: ref.watch(meetingsProvider).value,
    now: ref.watch(nowProvider),
  );
});

class MeetingRepository {
  MeetingRepository(this._client);

  final SupabaseClient _client;

  Future<List<Meeting>?> load(String coupleId) async {
    try {
      final rows = await _client
          .from('meetings')
          .select('id, met_on, last_day, '
              'meeting_photos(user_id, storage_path, words)')
          .eq('couple_id', coupleId)
          .order('met_on', ascending: false);
      final uid = _client.auth.currentUser?.id;
      return [for (final row in rows) Meeting.fromRow(row, uid)];
    } on PostgrestException catch (e) {
      if (isMissing(e)) return null;
      rethrow;
    }
  }

  /// Keeps your page. Whoever comes first also records the visit itself.
  Future<void> keep(
    String coupleId, {
    required DateTime metOn,
    required DateTime lastDay,
    File? photo,
    String? oldPhoto,
    String? words,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    var path = oldPhoto;
    if (photo != null) {
      // A new name each time, so an old picture never lingers on a phone.
      path = '$coupleId/$uid/met-${isoDate(metOn)}-'
          '${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _client.storage
          .from('photos')
          .uploadBinary(path, await photo.readAsBytes());
    }
    await _client.from('meetings').upsert(
      {
        'couple_id': coupleId,
        'met_on': isoDate(metOn),
        'last_day': isoDate(lastDay),
      },
      onConflict: 'couple_id, met_on',
      ignoreDuplicates: true,
    );
    final row = await _client
        .from('meetings')
        .select('id')
        .eq('couple_id', coupleId)
        .eq('met_on', isoDate(metOn))
        .single();
    await _client.from('meeting_photos').upsert({
      'meeting_id': row['id'],
      'user_id': uid,
      'storage_path': path,
      'words': words,
    }, onConflict: 'meeting_id, user_id');
    if (photo != null && oldPhoto != null) {
      try {
        await _client.storage.from('photos').remove([oldPhoto]);
      } catch (_) {
        // The new one is saved. An old file nobody sees is no reason to fail.
      }
    }
  }
}
