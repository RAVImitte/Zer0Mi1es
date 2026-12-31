import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/time/clock_provider.dart';
import '../../core/utils/names.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../figure/domain/figure.dart';
import '../home/presentation/providers/couple_state.dart';
import '../home/presentation/providers/partner_status_provider.dart';
import '../people/data/people.dart';
import '../today/presentation/providers/ritual_providers.dart';
import '../visit/data/visit_repository.dart';
import 'widget_snapshot.dart';

/// What the widget should show, or null while something is still loading. A
/// half-loaded day must not replace a good one.
final widgetSnapshotProvider = Provider.autoDispose<WidgetSnapshot?>((ref) {
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  final people = ref.watch(peopleProvider).value;
  final today = ref.watch(liveTodayProvider);
  final known = ref.watch(
    partnerStatusProvider.select((s) => s.unwrapPrevious().asData != null),
  );
  if (coupleId == null || people == null || today == null || !known) {
    return null;
  }
  final moods = ref.watch(cardMoodProvider);
  return WidgetSnapshot(
    coupleId: coupleId,
    name: firstName(ref.watch(partnerNameProvider).value),
    zone: people.partner?.timezone,
    mood: moods.theirMood,
    asleep: moods.theyAreAsleep,
    myMood: moods.myMood,
    iAmAsleep: moods.iAmAsleep,
    figure: ref.watch(partnerFigureProvider),
    clothes:
        ref.watch(partnerClothesProvider) ??
        Clothes.defaultFor(
          ref.watch(partnerRoleProvider).value,
          ref.watch(partnerFigureProvider).gender,
        ),
    myFigure: ref.watch(myFigureProvider),
    myClothes:
        ref.watch(myClothesProvider) ??
        Clothes.defaultFor(
          ref.watch(myRoleProvider).value,
          ref.watch(myFigureProvider).gender,
        ),
    visit: ref.watch(visitDateProvider).value,
    day: ref.watch(sharedDayProvider),
    question: pairStatus(today.question, opened: today.questionTurned),
    photo: pairStatus(today.photo, opened: today.photoTurned),
  );
});

Timer? _wait;
Future<void> _last = Future.value();

/// Keeps the widget in step while Home is alive.
void bindHomeWidget(WidgetRef ref) {
  ref.listen(widgetSnapshotProvider, (before, now) {
    if (now == null) return;
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 350), () => _save(now));
  });
  ref.listen(activeCoupleIdProvider, (before, now) {
    if (now.hasValue && !now.isLoading && now.value == null) {
      _run(() => clearWidget('unpaired'));
    }
  });
}

/// Saves straight away, for when the app is about to be put away.
void flushHomeWidget(WidgetRef ref) {
  if (!(_wait?.isActive ?? false)) return;
  _wait!.cancel();
  final now = ref.read(widgetSnapshotProvider);
  if (now != null) _save(now);
}

void cancelHomeWidget() => _wait?.cancel();

/// Without this, a signed-out phone would keep showing the partner.
Future<void> forgetHomeWidget() {
  _wait?.cancel();
  return _run(() => clearWidget('signed_out'));
}

void _save(WidgetSnapshot snapshot) =>
    unawaited(_run(() => saveSnapshot(snapshot)));

/// One at a time, in order.
Future<void> _run(Future<void> Function() job) {
  if (kIsWeb || !Platform.isAndroid) return Future.value();
  return _last = _last.then((_) async {
    try {
      await job();
    } catch (e) {
      debugPrint('widget not updated: $e');
    }
  });
}
