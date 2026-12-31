import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/time/clock_provider.dart';
import '../../data/supabase_outfit_repository.dart';

final partnerOutfitProvider = StreamProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, coupleId) {
  ref.watch(sharedDayProvider);
  return ref.watch(outfitRepositoryProvider).watchPartnerOutfit(coupleId);
});

final myOutfitProvider = StreamProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, coupleId) {
  ref.watch(sharedDayProvider);
  return ref.watch(outfitRepositoryProvider).watchMyOutfit(coupleId);
});
