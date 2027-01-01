import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/iso_date.dart';
import '../../figure/domain/figure.dart';
import '../domain/outfit_repository.dart';

final outfitRepositoryProvider = Provider<OutfitRepository>((ref) {
  return SupabaseOutfitRepository(ref.watch(supabaseClientProvider));
});

class SupabaseOutfitRepository implements OutfitRepository {
  SupabaseOutfitRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<void> saveOutfit(String coupleId, Clothes clothes) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;

    final today = sharedDay();
    await _client.from('daily_outfits').upsert({
      'couple_id': coupleId,
      'user_id': uid,
      'date': today,
      'top_color': _hex(clothes.top),
      'bottom_color': _hex(clothes.bottom),
      'top_kind': clothes.topKind.name,
      'bottom_kind': clothes.bottomKind.name,
    }, onConflict: 'couple_id, user_id, date');
  }

  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  @override
  Future<bool> hasOutfitForToday(String coupleId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return false;

    final data = await _client
        .from('daily_outfits')
        .select('id')
        .eq('couple_id', coupleId)
        .eq('user_id', uid)
        .eq('date', sharedDay())
        .maybeSingle();

    return data != null;
  }

  @override
  Stream<Map<String, dynamic>?> watchPartnerOutfit(String coupleId) async* {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      yield null;
      return;
    }

    final today = sharedDay();
    yield await _client
        .from('daily_outfits')
        .select()
        .eq('couple_id', coupleId)
        .neq('user_id', uid)
        .eq('date', today)
        .maybeSingle();

    yield* _client
        .from('daily_outfits')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        .neq('user_id', uid)
        .eq('date', today)
        .map((data) => data.isNotEmpty ? data.first : null);
  }

  @override
  Stream<Map<String, dynamic>?> watchMyOutfit(String coupleId) async* {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      yield null;
      return;
    }

    final today = sharedDay();
    yield await _client
        .from('daily_outfits')
        .select()
        .eq('couple_id', coupleId)
        .eq('user_id', uid)
        .eq('date', today)
        .maybeSingle();

    yield* _client
        .from('daily_outfits')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        .eq('user_id', uid)
        .eq('date', today)
        .map((data) => data.isNotEmpty ? data.first : null);
  }
}
