import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../auth/data/supabase_auth_repository.dart';
import '../../../couple/data/supabase_couple_repository.dart';
import '../../data/supabase_voice_repository.dart';
import '../../domain/voice_drop.dart';

/// The partner's voice notes that have not expired, newest first.
final partnerVoicesProvider = StreamProvider.autoDispose<List<VoiceDrop>>((ref) {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return Stream.value(const []);
  return ref.watch(voiceRepositoryProvider).watchPartnerDrops(id);
});

final heardVoicesProvider =
    NotifierProvider<HeardVoices, Set<String>>(HeardVoices.new);

class HeardVoices extends Notifier<Set<String>> {
  static const _keep = 60;

  @override
  Set<String> build() {
    ref.watch(currentUserIdProvider);
    _load();
    return const {};
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    state = {...state, ...?prefs.getStringList(CacheKeys.dismissedVoiceIds)};
  }

  Future<void> heard(String id) async {
    if (state.contains(id)) return;
    state = {...state, id};
    final prefs = await SharedPreferences.getInstance();
    final all = state.toList();
    await prefs.setStringList(CacheKeys.dismissedVoiceIds,
        all.sublist(all.length > _keep ? all.length - _keep : 0));
  }
}

final newVoiceCountProvider = Provider.autoDispose<int>((ref) {
  final heard = ref.watch(heardVoicesProvider);
  final voices = ref.watch(partnerVoicesProvider).value ?? const [];
  return voices.where((v) => !heard.contains(v.id)).length;
});
