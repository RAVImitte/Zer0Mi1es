import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../connection/data/supabase_connection_repository.dart';
import '../../../connection/domain/love_drop_message.dart';
import '../../../couple/data/supabase_couple_repository.dart';

final loveDropsProvider =
    StreamProvider.autoDispose.family<LoveDropMessage, String>((ref, coupleId) {
  return ref.watch(connectionRepositoryProvider).watchLoveDrops(coupleId);
});

/// Cards the partner left while this phone was closed or asleep.
final awayDropsProvider =
    NotifierProvider.autoDispose<AwayDrops, List<AwayDrop>>(AwayDrops.new);

class AwayDrops extends Notifier<List<AwayDrop>> {
  /// Older cards are history, not news.
  static const _window = Duration(hours: 24);

  @override
  List<AwayDrop> build() => const [];

  Future<void> check() async {
    final coupleId = ref.read(activeCoupleIdProvider).value;
    if (coupleId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = CacheKeys.dropsSeen(coupleId);
      final seen = DateTime.tryParse(prefs.getString(key) ?? '');
      if (seen == null) {
        // First open on this phone. Do not replay old history.
        await _markSeen(DateTime.now());
        return;
      }
      final oldest = DateTime.now().subtract(_window);
      final drops = await ref
          .read(connectionRepositoryProvider)
          .fetchDropsSince(coupleId, seen.isAfter(oldest) ? seen : oldest);
      if (!ref.mounted || drops.isEmpty) return;
      state = groupDrops(drops);
    } catch (e) {
      debugPrint('checking for cards failed: $e');
    }
  }

  Future<void> clear() async {
    final last = state.isEmpty ? null : state.last.createdAt;
    state = const [];
    // Server time of the last card seen, so a slow phone clock skips nothing.
    if (last != null) await _markSeen(last);
  }

  /// A note that arrives while Home is open comes up like the others.
  void addLive(AwayDrop drop) => state = [...state, drop];

  /// One card was put away. Cards are dealt oldest first.
  Future<void> putAway(AwayDrop drop) async {
    state = [
      for (final one in state)
        if (!identical(one, drop)) one,
    ];
    await _markSeen(drop.createdAt);
  }

  /// A card that arrived while the app was open counts as seen.
  Future<void> sawLive() => _markSeen(DateTime.now());

  Future<void> _markSeen(DateTime at) async {
    final coupleId = ref.read(activeCoupleIdProvider).value;
    if (coupleId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final key = CacheKeys.dropsSeen(coupleId);
    // Only ever forwards, so closing an old stack cannot replay newer cards.
    final before = DateTime.tryParse(prefs.getString(key) ?? '');
    if (before != null && !at.isAfter(before)) return;
    await prefs.setString(key, at.toUtc().toIso8601String());
  }
}
