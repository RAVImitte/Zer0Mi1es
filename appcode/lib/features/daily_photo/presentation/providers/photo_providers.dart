import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/supabase_providers.dart';
import '../../../../core/time/clock_provider.dart';
import '../../../today/presentation/providers/today_signal.dart';
import '../../data/supabase_photo_repository.dart';
import '../../domain/daily_photo.dart';

final todayPhotosProvider =
    StreamProvider.autoDispose.family<List<DailyPhoto>, String>((ref, coupleId) {
  ref.watch(sharedDayProvider);
  return ref.watch(photoRepositoryProvider).watchTodayPhotos(coupleId);
});

final partnerPhotoStatusProvider =
    StreamProvider.autoDispose.family<bool, String>((ref, coupleId) {
  ref.watch(sharedDayProvider);
  final controller = StreamController<bool>();
  final repo = ref.watch(photoRepositoryProvider);
  final client = ref.watch(supabaseClientProvider);

  bool? shown;
  var asked = 0;

  Future<void> fetchStatus() async {
    final turn = ++asked;
    try {
      final hasUploaded = await repo.hasPartnerUploadedPhoto(coupleId);
      if (controller.isClosed || turn != asked) return;
      controller.add(shown = hasUploaded);
    } catch (e, st) {
      // With something on screen, the next look will do.
      if (controller.isClosed || turn != asked || shown != null) return;
      controller.addError(e, st);
    }
  }

  fetchStatus();
  ref.listen(todaySignalProvider, (_, look) {
    if (!(look.routine && (shown ?? false))) fetchStatus();
  });

  final channel = client.channel('public:daily_photos_status:$coupleId');
  channel
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'daily_photos',
        callback: (_) => fetchStatus(),
      )
      .subscribe();

  ref.onDispose(() {
    client.removeChannel(channel);
    controller.close();
  });

  return controller.stream;
});
