import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../auth/data/supabase_auth_repository.dart';
import '../deck/data/deck_repository.dart';
import '../deck/domain/kept_day.dart';
import '../matches/match.dart';
import '../promises/data/promise_repository.dart';

/// Something the two of them earn together. Stickers are only ever added:
/// none of them needs days in a row, and nothing is lost by missing a day.
@immutable
class Sticker {
  const Sticker({
    required this.id,
    required this.title,
    required this.how,
    required this.goal,
    required this.count,
    required this.icon,
    required this.color,
  });

  final String id;
  final String title;
  final String how;
  final int goal;
  final int count;
  final IconData icon;
  final Color color;

  bool get earned => count >= goal;
}

String _plain(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

bool _guessed(String? guess, String answer) {
  final said = _plain(guess ?? '');
  return said.isNotEmpty && said == _plain(answer);
}

/// Worked out from what is already saved, so both phones always agree.
List<Sticker> stickersFrom({
  required List<KeptDay> days,
  int promisesUsed = 0,
}) {
  final photos =
      days.where((d) => d.myPhoto != null && d.partnerPhoto != null).length;
  final twins = days
      .where((d) => outfitMatch(d.myClothes, d.partnerClothes) != null)
      .length;
  final guesses = days
      .where((d) =>
          _guessed(d.myGuess, d.partnerAnswer) ||
          _guessed(d.partnerGuess, d.myAnswer))
      .length;
  Sticker one(String id, String title, String how, int goal, int count,
          IconData icon, Color color) =>
      Sticker(
          id: id,
          title: title,
          how: how,
          goal: goal,
          count: count,
          icon: icon,
          color: color);
  return [
    one('answer1', 'Hello, you', 'Both answer a question', 1, days.length,
        AppIcons.question, AppColors.blush),
    one('photo1', 'Say cheese', 'Both add a photo on a day you answer', 1,
        photos, AppIcons.camera, AppColors.sky),
    one('twin1', 'Twinning', 'Match outfits on a day you answer', 1, twins,
        AppIcons.outfit, AppColors.sun),
    one('answer7', 'Lucky seven', 'Answer together on 7 days', 7, days.length,
        AppIcons.star, AppColors.mint),
    one('promise1', 'Kept my word', 'Use a promise', 1, promisesUsed,
        AppIcons.promise, AppColors.dawn),
    one('guess1', 'Mind reader', 'Guess an answer word for word', 1, guesses,
        AppIcons.eye, const Color(0xFFBCA7E8)),
    one('photo10', 'Photo album', '10 days with a photo each', 10, photos,
        AppIcons.together, AppColors.blush),
    one('twin5', 'Same wardrobe', 'Match outfits on 5 days', 5, twins,
        AppIcons.love, AppColors.sky),
    one('answer30', 'Thirty talks', 'Answer together on 30 days', 30,
        days.length, AppIcons.chat, AppColors.sun),
    one('answer100', 'A hundred!', 'Answer together on 100 days', 100,
        days.length, AppIcons.crown, AppColors.mint),
  ];
}

final stickersProvider = Provider.autoDispose<List<Sticker>?>((ref) {
  final days = ref.watch(deckProvider).value;
  if (days == null) return null;
  final promises = ref.watch(promisesProvider).value ?? const [];
  return stickersFrom(
    days: days,
    promisesUsed: promises.where((p) => p.used).length,
  );
});

/// Stickers this phone has already shown. Null until loaded.
final stickersSeenProvider =
    NotifierProvider<StickersSeen, Set<String>?>(StickersSeen.new);

class StickersSeen extends Notifier<Set<String>?> {
  @override
  Set<String>? build() {
    ref.watch(currentUserIdProvider);
    _load();
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    state = {...?state, ...?prefs.getStringList(CacheKeys.stickersSeen)};
  }

  Future<void> saw(Iterable<String> ids) async {
    state = {...?state, ...ids};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(CacheKeys.stickersSeen, state!.toList());
  }
}
