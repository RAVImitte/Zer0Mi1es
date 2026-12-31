import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/time/clock_provider.dart';
import '../../../../core/utils/color_parser.dart';
import '../../../auth/data/supabase_auth_repository.dart';
import '../../../couple/data/supabase_couple_repository.dart';
import '../../../daily_photo/data/supabase_photo_repository.dart';
import '../../../daily_photo/domain/daily_photo.dart';
import '../../../daily_photo/presentation/providers/photo_providers.dart';
import '../../../daily_question/domain/daily_question_state.dart';
import '../../../daily_question/presentation/providers/question_providers.dart';
import '../../../figure/domain/figure.dart';
import '../../../home/home_memory.dart';
import '../../../outfit/presentation/providers/outfit_providers.dart';

/// Who has laid their card for one of today's pairs.
enum PairState { none, theirs, mine, both }

PairState pairState({required bool mine, required bool theirs}) =>
    switch ((mine, theirs)) {
      (true, true) => PairState.both,
      (true, false) => PairState.mine,
      (false, true) => PairState.theirs,
      _ => PairState.none,
    };

Clothes? clothesFromRow(Map<String, dynamic>? row) {
  if (row == null) return null;
  return Clothes(
    parseHexColor('${row['top_color']}', fallback: const Color(0xFFF7F4F0)),
    parseHexColor('${row['bottom_color']}', fallback: const Color(0xFF3C5680)),
    // Outfits saved before clothes had shapes read as a T-shirt and jeans.
    topKind: TopKind.values.asNameMap()[row['top_kind']] ?? TopKind.tee,
    bottomKind:
        BottomKind.values.asNameMap()[row['bottom_kind']] ?? BottomKind.jeans,
  );
}

final myClothesProvider = Provider.autoDispose<Clothes?>((ref) {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return null;
  final live = ref.watch(myOutfitProvider(id));
  return live.hasValue
      ? clothesFromRow(live.value)
      : ref.watch(rememberedProvider)?.myClothes;
});

final partnerClothesProvider = Provider.autoDispose<Clothes?>((ref) {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return null;
  final live = ref.watch(partnerOutfitProvider(id));
  return live.hasValue
      ? clothesFromRow(live.value)
      : ref.watch(rememberedProvider)?.theirClothes;
});

/// Whether the server has said what both wear today, or could not.
final outfitsReadyProvider = Provider.autoDispose<bool>((ref) {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  if (id == null) return true;
  final both = [
    ref.watch(myOutfitProvider(id)),
    ref.watch(partnerOutfitProvider(id)),
  ];
  return both.every((one) => one.hasValue || one.hasError);
});

@immutable
class TodayPhotos {
  const TodayPhotos({this.mine, this.theirs, this.theyShared = false});

  final DailyPhoto? mine;

  /// Readable only after sharing your own.
  final DailyPhoto? theirs;
  final bool theyShared;

  PairState get pair =>
      pairState(mine: mine != null, theirs: theyShared || theirs != null);
}

final todayPhotosPairProvider =
    Provider.autoDispose<AsyncValue<TodayPhotos>>((ref) {
  final id = ref.watch(activeCoupleIdProvider.select((v) => v.value));
  final uid = ref.watch(currentUserIdProvider);
  if (id == null || uid == null) return const AsyncData(TodayPhotos());
  // Theirs may only become readable a moment after it was added.
  ref.listen(partnerPhotoStatusProvider(id), (before, now) {
    if (before?.value == false && now.value == true) {
      ref.invalidate(todayPhotosProvider(id));
    }
  });
  final status = ref.watch(partnerPhotoStatusProvider(id));
  final photos = ref.watch(todayPhotosProvider(id));
  // Saying "your turn" first and "unlock it" a moment later would be wrong.
  if (!status.hasValue && !status.hasError) return const AsyncLoading();
  final shared = status.value ?? false;
  return photos.whenData((photos) {
    DailyPhoto? find(bool Function(DailyPhoto) ok) {
      for (final photo in photos) {
        if (ok(photo)) return photo;
      }
      return null;
    }

    return TodayPhotos(
      mine: find((p) => p.userId == uid),
      theirs: find((p) => p.userId != uid),
      theyShared: shared,
    );
  });
});

final photoUrlProvider = FutureProvider.autoDispose.family<String, String>(
    (ref, path) => ref.watch(photoRepositoryProvider).getSignedUrl(path));

PairState questionPair(DailyQuestionState state) => pairState(
      mine: (state.myAnswer ?? '').trim().isNotEmpty,
      theirs: state.partnerHasAnswered,
    );

/// Pairs already turned over on this phone. A pair turns over once.
final turnedCardsProvider =
    NotifierProvider<TurnedCards, Set<String>>(TurnedCards.new);

class TurnedCards extends Notifier<Set<String>> {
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
    state = {...state, ...?prefs.getStringList(CacheKeys.turnedCards)};
  }

  Future<void> turn(String id) async {
    state = {...state, id};
    final prefs = await SharedPreferences.getInstance();
    final all = state.toList();
    await prefs.setStringList(CacheKeys.turnedCards,
        all.sublist(all.length > _keep ? all.length - _keep : 0));
  }
}

String questionCardId(String? connectionId) => 'question:$connectionId';
String photoCardId(String day) => 'photo:$day';

@immutable
class TodayStatus {
  const TodayStatus({
    required this.question,
    required this.photo,
    required this.outfit,
    this.questionTurned = false,
    this.photoTurned = false,
  });

  final PairState question;
  final PairState photo;
  final PairState outfit;
  final bool questionTurned;
  final bool photoTurned;

}

/// How far one shared thing is today. [locked] means theirs is in and stays
/// hidden until yours is.
enum CardStage {
  loading('Today'),
  yourTurn('Your turn'),
  locked('Unlock it'),
  waiting('Waiting'),
  ready('Open it'),
  done('Done');

  const CardStage(this.words);

  /// What Home and the widget say.
  final String words;
}

/// Null means it has not loaded.
CardStage pairStage(PairState? pair, {required bool opened}) => switch (pair) {
      null => CardStage.loading,
      PairState.none => CardStage.yourTurn,
      PairState.theirs => CardStage.locked,
      PairState.mine => CardStage.waiting,
      PairState.both => opened ? CardStage.done : CardStage.ready,
    };

String pairStatus(PairState? pair, {required bool opened}) =>
    pairStage(pair, opened: opened).words;

/// Clothes are never hidden, so there is nothing to unlock or open.
CardStage outfitStage(TodayStatus? today) => switch (today?.outfit) {
      null => CardStage.loading,
      PairState.none || PairState.theirs => CardStage.yourTurn,
      PairState.mine => CardStage.waiting,
      PairState.both => CardStage.done,
    };

String outfitStatus(TodayStatus? today) => switch (today?.outfit) {
      PairState.mine => 'Picked',
      PairState.both => 'Both set',
      _ => outfitStage(today).words,
    };

/// Today's cards, as last seen today until the server answers. Null when
/// neither is known.
final todayStatusProvider = Provider.autoDispose<TodayStatus?>((ref) =>
    ref.watch(liveTodayProvider) ?? ref.watch(rememberedProvider)?.today);

/// Null until today's cards have loaded.
final liveTodayProvider = Provider.autoDispose<TodayStatus?>((ref) {
  final question = ref.watch(dailyQuestionStateProvider).value;
  final photos = ref.watch(todayPhotosPairProvider).value;
  if (question == null || photos == null) return null;
  // What the question says before the couple is known is not an answer.
  if (question.status == QuestionStatus.loading &&
      ref.watch(activeCoupleIdProvider.select((v) => v.value)) != null) {
    return null;
  }
  final turned = ref.watch(turnedCardsProvider);
  return TodayStatus(
    question: questionPair(question),
    photo: photos.pair,
    outfit: pairState(
      mine: ref.watch(myClothesProvider) != null,
      theirs: ref.watch(partnerClothesProvider) != null,
    ),
    questionTurned: turned.contains(questionCardId(question.connectionId)),
    photoTurned: turned.contains(photoCardId(ref.watch(sharedDayProvider))),
  );
});
