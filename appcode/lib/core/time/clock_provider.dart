import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/iso_date.dart';
import '../utils/partner_scene.dart';

/// Ticks on each new minute so every clock on the card agrees.
final clockProvider = StreamProvider<DateTime>((ref) {
  final controller = StreamController<DateTime>();
  Timer? timer;

  void tick() {
    final now = DateTime.now();
    controller.add(now);
    timer = Timer(
      Duration(milliseconds: 60000 - (now.second * 1000 + now.millisecond) + 20),
      tick,
    );
  }

  tick();
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream;
});

final nowProvider =
    Provider<DateTime>((ref) => ref.watch(clockProvider).value ?? DateTime.now());

final mySceneProvider = Provider<PartnerScene>(
    (ref) => sceneForHour(ref.watch(nowProvider).hour));

/// Changes once a day, at the same instant on both phones.
final sharedDayProvider =
    Provider<String>((ref) => sharedDay(now: ref.watch(nowProvider)));
