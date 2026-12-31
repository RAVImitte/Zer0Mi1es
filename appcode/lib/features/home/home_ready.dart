import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/time/clock_provider.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../couple/data/supabase_couple_repository.dart';
import '../daily_question/presentation/providers/question_providers.dart';
import '../dates/special_date_repository.dart';
import '../meetings/meeting_repository.dart';
import '../people/data/people.dart';
import '../pet/pet_repository.dart';
import '../streaks/streak_repository.dart';
import '../today/presentation/providers/ritual_providers.dart';
import '../visit/data/visit_repository.dart';
import 'home_memory.dart';
import 'presentation/providers/partner_status_provider.dart';

bool _settled(AsyncValue<Object?> value) => !value.isLoading || value.hasError;

/// Whether Home can be drawn whole. It can straight away when this phone
/// remembers it, and otherwise once every part of it has loaded or failed.
final homeReadyProvider = Provider.autoDispose<bool>((ref) {
  final couple = ref.watch(activeCoupleIdProvider);
  if (!couple.hasValue) return couple.hasError;
  if (couple.value == null) return _settled(ref.watch(peopleProvider));
  final names = [
    ref.watch(partnerNameProvider),
    ref.watch(myRoleProvider),
    ref.watch(partnerRoleProvider),
  ];
  if (!names.every(_settled)) return false;
  if (ref.watch(rememberedProvider) != null) return true;
  // All are watched before any is judged, so they load side by side.
  final parts = [
    ref.watch(peopleProvider),
    ref.watch(partnerStatusProvider),
    ref.watch(dailyQuestionStateProvider),
    ref.watch(todayPhotosPairProvider),
    ref.watch(visitPlanProvider),
    ref.watch(specialDatesProvider),
    ref.watch(petProvider),
    ref.watch(daysBothDidProvider),
  ];
  final dressed = ref.watch(outfitsReadyProvider);
  return parts.every(_settled) && dressed;
});

/// Whether what is on Home came from the server, not from memory. Until then
/// nothing may celebrate or be saved.
final homeLiveProvider = Provider.autoDispose<bool>((ref) =>
    ref.watch(peopleProvider.select((p) => p.value?.partner != null)) &&
    ref.watch(partnerStatusProvider
        .select((s) => s.unwrapPrevious().asData != null)) &&
    ref.watch(liveTodayProvider) != null &&
    ref.watch(outfitsReadyProvider));

/// Home as it looks now, to be saved for the next start. Null unless every part
/// of it is fresh from the server.
final homeToRememberProvider = Provider.autoDispose<HomeMemory?>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  final coupleId = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (uid == null || coupleId == null || !ref.watch(homeLiveProvider)) {
    return null;
  }
  final rest = [
    ref.watch(peopleProvider),
    ref.watch(visitPlanProvider),
    ref.watch(meetingsProvider),
    ref.watch(specialDatesProvider),
    ref.watch(petProvider),
  ];
  if (!rest.every((one) => one.hasValue && !one.isLoading && !one.hasError)) {
    return null;
  }
  return HomeMemory(
    uid: uid,
    coupleId: coupleId,
    day: ref.watch(sharedDayProvider),
    people: ref.watch(knownPeopleProvider) ?? const People(),
    status: ref.watch(partnerStatusProvider).value ?? const PartnerStatus(),
    today: ref.watch(liveTodayProvider),
    myClothes: ref.watch(myClothesProvider),
    theirClothes: ref.watch(partnerClothesProvider),
    photos: ref.watch(todayPhotosPairProvider).value,
    plan: ref.watch(knownVisitPlanProvider),
    stage: ref.watch(visitStageProvider),
    dates: ref.watch(knownDatesProvider),
    pet: ref.watch(knownPetProvider),
    streaks: ref.watch(streaksProvider),
  );
});
